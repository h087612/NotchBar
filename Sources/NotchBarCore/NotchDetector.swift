import AppKit
import CoreGraphics

/// AppKit supplies the safe areas in global screen coordinates. WindowServer uses a top-left origin.
public struct ScreenNotchGeometry: Equatable, Sendable {
    public let cgScreenBounds: CGRect
    public let menuBarHeight: CGFloat
    public let hasNotch: Bool
    public let notchMinX: CGFloat
    public let notchMaxX: CGFloat

    public var globalRightAreaMinX: CGFloat {
        cgScreenBounds.minX + (hasNotch ? notchMaxX : 0)
    }

    static func screenIndex(containing point: CGPoint, in frames: [CGRect]) -> Int? {
        if let strict = frames.firstIndex(where: {
            point.x >= $0.minX && point.x < $0.maxX && point.y >= $0.minY && point.y < $0.maxY
        }) {
            return strict
        }
        // The top and outer edges are part of the display even when the cursor rests against them.
        return frames.firstIndex {
            point.x >= $0.minX && point.x <= $0.maxX && point.y >= $0.minY && point.y <= $0.maxY
        }
    }

    @MainActor static func menuScreen() -> NSScreen? {
        let screens = NSScreen.screens
        let point = NSEvent.mouseLocation
        if let index = screenIndex(containing: point, in: screens.map(\.frame)) {
            return screens[index]
        }
        return NSScreen.main ?? screens.first
    }

    @MainActor static func geometry(for screen: NSScreen) -> Self {
        let frame = screen.frame
        let primaryHeight = NSScreen.screens.first?.frame.maxY ?? frame.maxY
        let bounds = CGRect(x: frame.minX, y: primaryHeight - frame.maxY, width: frame.width, height: frame.height)
        let top = screen.safeAreaInsets.top
        let bar = max(24, frame.maxY - screen.visibleFrame.maxY, top)
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea,
           top > 0, right.minX > left.maxX {
            return Self(cgScreenBounds: bounds, menuBarHeight: bar, hasNotch: true,
                        notchMinX: left.maxX - frame.minX, notchMaxX: right.minX - frame.minX)
        }
        return Self(cgScreenBounds: bounds, menuBarHeight: bar, hasNotch: false, notchMinX: 0, notchMaxX: 0)
    }

    func accepts(_ rect: CGRect, onScreen: Bool?) -> Bool {
        let screen = cgScreenBounds
        guard (screen.minY - 4 ... screen.minY + 8).contains(rect.minY),
              (12 ... max(54, menuBarHeight + 16)).contains(rect.height),
              (6 ... 420).contains(rect.width),
              rect.maxX > screen.minX, rect.minX < screen.maxX else { return false }
        if onScreen == true {
            return rect.midX >= screen.minX && rect.midX < screen.maxX
        }
        // Inactive status items are often parked at the global or display origin.
        return abs(rect.minX) >= 0.5 && abs(rect.minX - screen.minX) >= 0.5
    }
}

public enum StatusItemVisibility: Equatable, Sendable {
    case blockedByNotch, unconfirmed, visible
}

public struct MenuBarAppItem: Equatable, Sendable {
    public let windowID: CGWindowID
    public let pid: pid_t
    public let ownerName: String
    public let displayName: String
    public let bundleID: String?
    public let bounds: CGRect
    public let visibility: StatusItemVisibility
    // Keep the actual process instance for this menu session. PIDs can be reused.
    let application: NSRunningApplication?

    public init(windowID: CGWindowID, pid: pid_t, ownerName: String, displayName: String, bundleID: String?,
                bounds: CGRect, visibility: StatusItemVisibility, application: NSRunningApplication? = nil) {
        self.windowID = windowID
        self.pid = pid
        self.ownerName = ownerName
        self.displayName = displayName
        self.bundleID = bundleID
        self.bounds = bounds
        self.visibility = visibility
        self.application = application
    }

    var liveApplication: NSRunningApplication? {
        guard let application, !application.isTerminated, application.processIdentifier == pid,
              application.bundleIdentifier == bundleID,
              application == NSRunningApplication(processIdentifier: pid) else { return nil }
        return application
    }
}

struct StatusWindow: Sendable {
    static let level = Int(CGWindowLevelForKey(.statusWindow))
    let id: CGWindowID
    let pid: pid_t
    let owner: String
    let bounds: CGRect
    let onScreen: Bool?

    init?(_ entry: [String: Any]) {
        guard entry[kCGWindowLayer as String] as? Int == Self.level,
              let id = entry[kCGWindowNumber as String] as? UInt32, id != kCGNullWindowID,
              let pid = entry[kCGWindowOwnerPID as String] as? Int32, pid > 0,
              let raw = entry[kCGWindowBounds as String] as? [String: Any],
              let bounds = CGRect(dictionaryRepresentation: raw as CFDictionary) else { return nil }
        self.id = id
        self.pid = pid
        self.owner = entry[kCGWindowOwnerName as String] as? String ?? L10n.unknownApp
        self.bounds = bounds
        self.onScreen = entry[kCGWindowIsOnscreen as String] as? Bool
    }

    func matches(_ item: MenuBarAppItem) -> Bool {
        id == item.windowID && pid == item.pid && bounds == item.bounds
    }
}

struct MenuSnapshot {
    let blocked: [MenuBarAppItem]
    let visible: [MenuBarAppItem]
    let geometry: ScreenNotchGeometry
}

public enum NotchDetector {
    private static let systemBundleIDs: Set<String> = [
        "com.apple.controlcenter", "com.apple.Spotlight", "com.apple.TextInputMenuAgent",
        "com.apple.systemuiserver", "com.apple.Siri"
    ]
    private static let systemOwnerNames: Set<String> = [
        "Control Center", "控制中心", "Spotlight", "聚焦", "TextInputMenuAgent", "SystemUIServer", "Siri"
    ]

    public static func isSystemItem(bundleID: String?, ownerName: String) -> Bool {
        if let bundleID { return systemBundleIDs.contains(bundleID) }
        return systemOwnerNames.contains(ownerName)
    }

    /// A missing on-screen flag means the window is not ordered on screen, not why it is hidden.
    public static func classify(
        pid: pid_t, selfPID: pid_t, ownerName: String, bundleID: String?, bounds: CGRect,
        isOnScreen: Bool?, geometry: ScreenNotchGeometry, nextToVisible: Bool = false
    ) -> StatusItemVisibility? {
        guard pid > 0, pid != selfPID, !isSystemItem(bundleID: bundleID, ownerName: ownerName),
              geometry.accepts(bounds, onScreen: isOnScreen) else { return nil }
        let edge = geometry.globalRightAreaMinX
        if isOnScreen == true {
            return geometry.hasNotch && bounds.minX < edge - 2 ? .blockedByNotch : .visible
        }
        if bounds.minX < edge {
            return geometry.hasNotch ? .blockedByNotch : .unconfirmed
        }
        // A hidden item can start just outside the notch, or end where the first visible icon starts.
        // Don't send mouse events to such an item, even when it is geometrically inside the screen.
        if (geometry.hasNotch && bounds.minX <= edge + 2) || nextToVisible { return .unconfirmed }
        return nil
    }

    @MainActor static func scanNow(on screen: NSScreen? = nil) -> MenuSnapshot? {
        guard let screen = screen ?? ScreenNotchGeometry.menuScreen(),
              let list = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        let geometry = ScreenNotchGeometry.geometry(for: screen)
        let windows = list.compactMap(StatusWindow.init).filter { geometry.accepts($0.bounds, onScreen: $0.onScreen) }
        return snapshot(windows, geometry: geometry, selfPID: ProcessInfo.processInfo.processIdentifier)
    }

    struct AppProcessInfo {
        let bundleID: String?
        let localizedName: String?
        let isTerminated: Bool
        let application: NSRunningApplication?
    }

    static func adjacentOffscreenIDs(in windows: [StatusWindow]) -> Set<CGWindowID> {
        let onScreenRects = windows.filter { $0.onScreen == true }.map(\.bounds)
        var frontier = onScreenRects
        var candidates = windows.filter { window in
            window.onScreen != true && !onScreenRects.contains(where: {
                $0.contains(CGPoint(x: window.bounds.midX, y: window.bounds.midY))
            })
        }
        var adjacentIDs = Set<CGWindowID>()
        var expanded = true
        while expanded {
            expanded = false
            var remaining: [StatusWindow] = []
            for window in candidates {
                let rect = window.bounds
                let touches = frontier.contains {
                    abs($0.minX - rect.maxX) <= 2 && abs($0.midY - rect.midY) <= 4
                }
                if touches {
                    adjacentIDs.insert(window.id)
                    frontier.append(rect)
                    expanded = true
                } else {
                    remaining.append(window)
                }
            }
            candidates = remaining
        }
        return adjacentIDs
    }

    static func snapshot(
        _ windows: [StatusWindow],
        geometry: ScreenNotchGeometry,
        selfPID: pid_t,
        lookup: (pid_t) -> AppProcessInfo? = { pid in
            guard let app = NSRunningApplication(processIdentifier: pid) else { return nil }
            return AppProcessInfo(
                bundleID: app.bundleIdentifier,
                localizedName: app.localizedName,
                isTerminated: app.isTerminated,
                application: app
            )
        }
    ) -> MenuSnapshot {
        var blocked: [MenuBarAppItem] = [], visible: [MenuBarAppItem] = []
        var seen = Set<CGWindowID>()
        let inView = windows.filter { $0.onScreen == true }.map(\.bounds)
        let adjacentIDs = adjacentOffscreenIDs(in: windows)
        for window in windows {
            guard window.pid != selfPID, seen.insert(window.id).inserted,
                  let app = lookup(window.pid), !app.isTerminated,
                  !AppIdentity.isSelf(bundleID: app.bundleID) else { continue }
            let rect = window.bounds
            let adjacent = adjacentIDs.contains(window.id)
            guard let state = classify(pid: window.pid, selfPID: selfPID, ownerName: window.owner,
                                       bundleID: app.bundleID, bounds: rect, isOnScreen: window.onScreen,
                                       geometry: geometry, nextToVisible: adjacent) else { continue }
            if state == .unconfirmed && inView.contains(where: { $0.contains(CGPoint(x: rect.midX, y: rect.midY)) }) {
                continue
            }
            let name = app.localizedName.flatMap { $0.isEmpty ? nil : $0 } ?? window.owner
            let item = MenuBarAppItem(windowID: window.id, pid: window.pid, ownerName: window.owner,
                                      displayName: name, bundleID: app.bundleID, bounds: rect,
                                      visibility: state, application: app.application)
            if state == .visible { visible.append(item) } else { blocked.append(item) }
        }
        blocked.sort { $0.bounds.minX > $1.bounds.minX }
        visible.sort { $0.bounds.minX < $1.bounds.minX }
        return MenuSnapshot(blocked: blocked, visible: visible, geometry: geometry)
    }

    /// Only query again when the user chooses an action. Never click the old location after a move.
    static func currentWindow(for item: MenuBarAppItem) -> StatusWindow? {
        guard let windows = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]],
              let entry = windows.first(where: { $0[kCGWindowNumber as String] as? UInt32 == item.windowID }),
              let current = StatusWindow(entry), current.matches(item) else { return nil }
        return current
    }

    @MainActor public static func menuIcon(for item: MenuBarAppItem) -> NSImage? {
        let icon = item.application?.icon?.copy() as? NSImage
            ?? NSImage(systemSymbolName: "app.dashed", accessibilityDescription: item.displayName)
        icon?.size = NSSize(width: 18, height: 18)
        return icon
    }
}
