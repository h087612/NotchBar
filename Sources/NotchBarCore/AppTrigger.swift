import AppKit
import ApplicationServices
import CoreGraphics

/// Resolve a menu snapshot to a live application before doing anything to it.
enum AppTrigger {
    static var changed: String { L10n.targetChanged }
    static var needsAccess: String { L10n.needsAccess }

    enum Action { case openWindow, accessibility, click, requestAccess, unavailable }

    static func action(for state: StatusItemVisibility, regular: Bool, trusted: Bool, canPost: Bool) -> Action {
        if state == .unconfirmed && regular { return .openWindow }
        if trusted { return .accessibility }
        if state == .visible && canPost { return .click }
        return regular ? .openWindow : .requestAccess
    }

    @MainActor static func trigger(_ item: MenuBarAppItem) async -> String? {
        guard let app = item.liveApplication else { return changed }
        let regular = app.activationPolicy == .regular
        let trusted = AXIsProcessTrusted()
        var method = action(for: item.visibility, regular: regular, trusted: trusted,
                            canPost: item.visibility == .visible && CGPreflightPostEventAccess())
        if method == .accessibility {
            let result = await Task.detached(priority: .userInitiated) { pressExtra(item) }.value
            switch result {
            case .sent: return nil
            case .uncertain: return L10n.appUncertain
            case .stale: return changed
            case .unsupported:
                if item.visibility == .visible && CGPreflightPostEventAccess() {
                    method = .click
                } else {
                    method = regular ? .openWindow : .unavailable
                }
            }
        }

        if method == .click {
            guard let window = NotchDetector.currentWindow(for: item), window.onScreen == true,
                  item.liveApplication != nil else { return changed }
            if sendClick(to: item) { return nil }
            method = regular ? .openWindow : .unavailable
        }
        if method == .openWindow {
            guard item.liveApplication != nil else { return changed }
            if let url = app.bundleURL {
                do {
                    let config = NSWorkspace.OpenConfiguration()
                    config.activates = true
                    _ = try await NSWorkspace.shared.openApplication(at: url, configuration: config)
                    return nil
                } catch {
                    return L10n.cannotOpenWindow(item.displayName)
                }
            }
            return app.activate(options: [.activateAllWindows]) ? nil : L10n.cannotActivate(item.displayName)
        }
        return method == .requestAccess ? needsAccess : L10n.menuUnsupported
    }

    static func quit(_ item: MenuBarAppItem) -> String? {
        guard let app = item.liveApplication, app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !isProtected(item), NotchDetector.currentWindow(for: item) != nil else { return changed }
        return app.terminate() ? nil : L10n.cannotQuit(item.displayName)
    }

    static func isProtected(_ item: MenuBarAppItem) -> Bool {
        guard let id = item.bundleID else { return true }
        return id.hasPrefix("com.apple.") || AppIdentity.isSelf(bundleID: id) || item.visibility == .unconfirmed
    }

    @MainActor static func requestAccessibilityPermission() {
        // The C SDK imports kAXTrustedCheckOptionPrompt as a mutable global in Swift 6.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Scope the fallback to the verified owner and window. Never warp or restore the user's cursor.
    private static func sendClick(to item: MenuBarAppItem) -> Bool {
        let point = CGPoint(x: item.bounds.midX, y: item.bounds.midY)
        guard item.visibility == .visible, CGPreflightPostEventAccess(),
              let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left),
              let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
        else { return false }
        for event in [down, up] {
            event.flags = []
            event.setIntegerValueField(.mouseEventClickState, value: 1)
            event.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: Int64(item.windowID))
            event.setIntegerValueField(.mouseEventWindowUnderMousePointerThatCanHandleThisEvent, value: Int64(item.windowID))
            event.postToPid(item.pid)
        }
        return true // Posted, not confirmed. Do not retry blindly.
    }

    /// If there are several extras, an absent coordinate is not a coordinate at zero.
    static func matchingExtra(_ points: [CGPoint?], in bounds: CGRect) -> Int? {
        if points.count == 1 && points[0] == nil { return 0 }
        let matches = points.indices.filter { index in
            guard let point = points[index] else { return false }
            return bounds.insetBy(dx: -1, dy: -2).contains(point) && point.x < bounds.maxX - 1
        }
        return matches.count == 1 ? matches.first : nil
    }

    static func preferredAXActions(advertised: [String]?) -> [String] {
        let supported = [kAXPressAction as String, kAXShowMenuAction as String]
        guard let advertised, !advertised.isEmpty else { return supported }
        let matched = supported.filter { advertised.contains($0) }
        return matched.isEmpty ? supported : matched
    }

    private enum PressResult { case sent, uncertain, stale, unsupported }

    /// All cross-process AX traffic runs off the main actor with bounded waits.
    private static func pressExtra(_ item: MenuBarAppItem) -> PressResult {
        guard item.liveApplication != nil, NotchDetector.currentWindow(for: item) != nil else { return .stale }
        let app = AXUIElementCreateApplication(item.pid)
        guard let ref = attribute(app, kAXExtrasMenuBarAttribute),
              CFGetTypeID(ref) == AXUIElementGetTypeID(),
              let children = attribute(ref as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement],
              !children.isEmpty else { return .unsupported }
        let points: [CGPoint?] = children.map { child in
            guard let value = attribute(child, kAXPositionAttribute),
                  CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
            var point = CGPoint.zero
            return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
        }
        guard let index = matchingExtra(points, in: item.bounds) else { return .unsupported }
        let target = children[index]
        guard item.liveApplication != nil else { return .stale }
        let actions = preferredAXActions(advertised: actionNames(target))
        AXUIElementSetMessagingTimeout(target, 0.7)
        var lastResult: AXError = .actionUnsupported
        for action in actions {
            lastResult = AXUIElementPerformAction(target, action as CFString)
            if lastResult != .actionUnsupported && lastResult != .notImplemented && lastResult != .attributeUnsupported {
                break
            }
        }
        switch lastResult {
        case .success: return .sent
        case .actionUnsupported, .notImplemented, .attributeUnsupported: return .unsupported
        case .invalidUIElement: return .stale
        default: return .uncertain
        }
    }

    private static func actionNames(_ element: AXUIElement) -> [String]? {
        AXUIElementSetMessagingTimeout(element, 0.2)
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success else { return nil }
        return names as? [String]
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        AXUIElementSetMessagingTimeout(element, 0.2)
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
}
