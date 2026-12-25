import AppKit
import ApplicationServices
import Carbon
import ServiceManagement

@MainActor public final class StatusBarController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let menu = NSMenu()
    private let autosaveKey = "NotchBar.ControlCenterItem"
    private let spacing = HostSpacingStore()
    private var statusItem: NSStatusItem?
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private static weak var sharedInstance: StatusBarController?

    private var session: MenuSnapshot?
    private var generation = 0
    private var tracking = false
    private var shortcutScreen: NSScreen?
    private var feedback: String?
    private var allowQuit = false
    private var didRelocateForCurrentLayout = false

    public func applicationDidFinishLaunching(_ notification: Notification) {
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { !$0.isTerminated && $0 != .current }) {
            NSApp.terminate(nil)
            return
        }
        NSApp.setActivationPolicy(.accessory)
        Self.sharedInstance = self
        menu.delegate = self
        menu.autoenablesItems = false
        registerGlobalHotkey()
        createStatusItem()
        checkPlacement()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let eventHandlerRef { RemoveEventHandler(eventHandlerRef) }
    }

    public func applicationDidChangeScreenParameters(_ notification: Notification) {
        didRelocateForCurrentLayout = false
        if statusItem != nil { checkPlacement() }
    }

    private func createStatusItem() {
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        let defaults = UserDefaults.standard
        let key = "NSStatusItem Preferred Position \(autosaveKey)"
        if defaults.object(forKey: key) == nil { defaults.set(1.0, forKey: key) }
        defaults.set(true, forKey: "NSStatusItem Visible \(autosaveKey)")
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = autosaveKey
        item.menu = menu
        statusItem = item
        updateIcon()
    }

    private func checkPlacement() {
        // One layout check per startup or display change. No polling.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, !tracking, !didRelocateForCurrentLayout, let window = statusItem?.button?.window,
                  let screen = window.screen ?? NSScreen.screens.first else { return }
            let geometry = ScreenNotchGeometry.geometry(for: screen)
            if geometry.hasNotch && window.frame.minX < geometry.globalRightAreaMinX {
                didRelocateForCurrentLayout = true
                UserDefaults.standard.set(1.0, forKey: "NSStatusItem Preferred Position \(autosaveKey)")
                createStatusItem()
            }
        }
    }

    private func updateIcon() {
        let symbol = feedback == nil ? "rectangle.topthird.inset.filled" : "exclamationmark.circle"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: feedback ?? L10n.tooltipDefault)?
            .withSymbolConfiguration(.init(pointSize: 13.5, weight: .medium))
        image?.isTemplate = true
        statusItem?.button?.image = image
        statusItem?.button?.toolTip = feedback ?? (hotKeyRef == nil ? L10n.tooltipDefault : L10n.tooltipHotkey)
    }

    private func report(_ message: String?) {
        guard let message else { return }
        feedback = message
        updateIcon()
    }

    // Populate only on demand. Opening the primary menu does not load icons for the submenu.
    public func menuNeedsUpdate(_ target: NSMenu) {
        if target !== menu {
            if target.numberOfItems == 0, let session { addRows(session.visible, to: target) }
            return
        }
        generation &+= 1
        menu.removeAllItems()
        // A shortcut already holds Option. Don't offer destructive alternate actions in this session.
        allowQuit = shortcutScreen == nil
        session = NotchDetector.scanNow(on: shortcutScreen)
        if let feedback {
            hint(feedback)
            menu.addItem(.separator())
            self.feedback = nil
            updateIcon()
        }
        if let session {
            if session.blocked.isEmpty {
                hint(L10n.noBlockedIcons)
            } else {
                menu.addItem(.sectionHeader(title: L10n.blockedHeader(session.blocked.count)))
                addRows(session.blocked, to: menu)
            }
            if !session.visible.isEmpty {
                menu.addItem(.separator())
                let root = NSMenuItem(title: L10n.visibleSubmenu(session.visible.count), action: nil, keyEquivalent: "")
                let sub = NSMenu()
                sub.autoenablesItems = false
                sub.delegate = self
                root.submenu = sub
                menu.addItem(root)
            }
        } else {
            hint(L10n.scanFailed)
        }

        menu.addItem(.separator())
        addSpacingControl()
        addLoginControl()
        if !AXIsProcessTrusted() {
            control(L10n.grantAccessibility, #selector(requestAccess))
        }
        if hotKeyRef == nil { hint(L10n.hotkeyUnavailable) }
        if let geometry = session?.geometry, geometry.hasNotch,
           let frame = statusItem?.button?.window?.frame, frame.minX < geometry.globalRightAreaMinX + 120 {
            hint(L10n.dragHint)
        }
        menu.addItem(.separator())
        if allowQuit, let session, (session.blocked + session.visible).contains(where: { !AppTrigger.isProtected($0) }) {
            hint(L10n.optionQuitHint)
        }
        let quitRow = control(L10n.quitSelf, #selector(quitSelf), key: "q")
        quitRow.toolTip = L10n.versionTooltip(AppIdentity.marketingVersion)
    }

    public func menuWillOpen(_ target: NSMenu) {
        if target === menu { tracking = true }
    }

    public func menuDidClose(_ target: NSMenu) {
        guard target === menu else { return }
        tracking = false
        let closed = generation
        // Let AppKit finish dispatching the selected action before releasing this session.
        DispatchQueue.main.async { [weak self] in
            guard let self, !tracking, generation == closed else { return }
            session = nil
            menu.removeAllItems()
        }
    }

    private func addRows(_ items: [MenuBarAppItem], to target: NSMenu) {
        guard let session else { return }
        let groups = Dictionary(grouping: session.blocked + session.visible, by: \.pid)
        for item in items {
            let siblings = groups[item.pid] ?? []
            var title = item.displayName
            if siblings.count > 1, let index = siblings.firstIndex(of: item) {
                title = L10n.numberedItem(title, index: index + 1)
            }
            let opensWindow = item.visibility == .unconfirmed && item.application?.activationPolicy == .regular
            if opensWindow {
                title = L10n.openWindowLabel(title)
            }
            let canOfferQuit = allowQuit && !AppTrigger.isProtected(item) &&
                siblings.first(where: { !AppTrigger.isProtected($0) }) == item
            let row = NSMenuItem(title: title, action: #selector(openItem(_:)), keyEquivalent: "")
            row.image = NotchDetector.menuIcon(for: item)
            row.representedObject = item
            row.target = self
            row.toolTip = opensWindow
                ? L10n.itemTooltipWindow
                : (canOfferQuit ? L10n.itemTooltipMenuQuit : L10n.itemTooltipMenu)
            target.addItem(row)

            guard canOfferQuit else { continue }
            let quit = NSMenuItem(title: L10n.quitApp(item.displayName), action: #selector(quitItem(_:)), keyEquivalent: "")
            quit.image = row.image
            quit.representedObject = item
            quit.target = self
            quit.isAlternate = true
            quit.keyEquivalentModifierMask = [.option]
            target.addItem(quit)
        }
    }

    private func hint(_ title: String) {
        let row = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        row.isEnabled = false
        menu.addItem(row)
    }

    @discardableResult private func control(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let row = NSMenuItem(title: title, action: action, keyEquivalent: key)
        row.target = self
        menu.addItem(row)
        return row
    }

    @objc private func openItem(_ sender: NSMenuItem) {
        guard let item = sender.representedObject as? MenuBarAppItem else { return }
        Task { @MainActor [weak self] in
            let message = await AppTrigger.trigger(item)
            self?.report(message)
        }
    }

    @objc private func quitItem(_ sender: NSMenuItem) {
        guard allowQuit, let item = sender.representedObject as? MenuBarAppItem else { return }
        report(AppTrigger.quit(item))
    }

    @objc private func requestAccess() { AppTrigger.requestAccessibilityPermission() }
    @objc private func quitSelf() { NSApp.terminate(nil) }

    private func addSpacingControl() {
        guard let state = spacing.snapshot() else { hint(L10n.spacingReadFailed); return }
        let row = control(L10n.compactSpacing, #selector(toggleSpacing(_:)))
        row.representedObject = state
        row.toolTip = L10n.compactSpacingTooltip
        row.state = state.enabled ? .on : .off
        if !state.canToggle {
            row.title = L10n.compactSpacingExternal
            row.isEnabled = false
        } else if state.original != nil && !state.enabled {
            row.state = .mixed
            row.title = L10n.restoreSpacingKeepingExternal
        }
    }

    @objc private func toggleSpacing(_ sender: NSMenuItem) {
        guard let state = sender.representedObject as? MenuBarSpacing else { return }
        switch state.toggle(in: spacing) {
        case .applied: break
        case .keptExternalChanges: report(L10n.keptExternalSpacing)
        case .stale: report(L10n.spacingStale)
        case .failed: report(L10n.spacingFailed)
        }
    }

    private func addLoginControl() {
        guard Bundle.main.bundleURL.pathExtension == "app" else { hint(L10n.loginRequiresBundle); return }
        let item = control(L10n.launchAtLogin, #selector(toggleLogin(_:)))
        let status = SMAppService.mainApp.status
        item.representedObject = status
        switch status {
        case .notRegistered: break
        case .enabled: item.state = .on
        case .requiresApproval:
            item.title = L10n.approveLogin
            item.state = .mixed
        default:
            item.title = L10n.loginUnavailable
            item.isEnabled = false
        }
    }

    @objc private func toggleLogin(_ sender: NSMenuItem) {
        let service = SMAppService.mainApp
        guard let status = sender.representedObject as? SMAppService.Status,
              status == service.status else { report(L10n.loginStale); return }
        do {
            switch status {
            case .enabled: try service.unregister()
            case .notRegistered: try service.register()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: report(L10n.loginUnavailable)
            }
            if status == .notRegistered && service.status == .requiresApproval {
                report(L10n.loginNeedsApproval)
            }
        } catch {
            report(L10n.loginFailed)
        }
    }

    static func hotkeyPopupPoint(
        screenFrame: CGRect,
        geometry: ScreenNotchGeometry,
        buttonWindowFrame: CGRect?
    ) -> NSPoint {
        let fallbackX = max(screenFrame.minX + 12, screenFrame.maxX - 240)
        let preferred = buttonWindowFrame.flatMap { frame -> CGFloat? in
            guard screenFrame.intersects(frame), frame.minX >= geometry.globalRightAreaMinX else { return nil }
            return min(max(frame.minX, screenFrame.minX + 12), fallbackX)
        }
        return NSPoint(x: preferred ?? fallbackX, y: screenFrame.maxY - geometry.menuBarHeight - 3)
    }

    private func openFromHotkey() {
        guard !tracking, let screen = ScreenNotchGeometry.menuScreen() else { return }
        shortcutScreen = screen
        defer { shortcutScreen = nil }
        let geometry = ScreenNotchGeometry.geometry(for: screen)
        let point = Self.hotkeyPopupPoint(
            screenFrame: screen.frame,
            geometry: geometry,
            buttonWindowFrame: statusItem?.button?.window?.frame
        )
        menu.popUp(positioning: nil, at: point, in: nil)
    }

    private func registerGlobalHotkey() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let callback: EventHandlerUPP = { _, _, _ in
            DispatchQueue.main.async { StatusBarController.sharedInstance?.openFromHotkey() }
            return noErr
        }
        let target = GetApplicationEventTarget()
        guard InstallEventHandler(target, callback, 1, &type, nil, &eventHandlerRef) == noErr else { return }
        let id = EventHotKeyID(signature: 0x4E424152, id: 1)
        if RegisterEventHotKey(UInt32(kVK_ANSI_B), UInt32(cmdKey | optionKey), id, target, 0, &hotKeyRef) != noErr {
            hotKeyRef = nil
            if let eventHandlerRef { RemoveEventHandler(eventHandlerRef) }
            eventHandlerRef = nil
        }
    }
}

@MainActor public enum NotchBarApp {
    public static func run() {
        let app = NSApplication.shared
        let controller = StatusBarController()
        app.delegate = controller
        withExtendedLifetime(controller) { app.run() }
    }
}
