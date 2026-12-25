import Foundation

public enum AppLanguage: String, Equatable, Sendable, CaseIterable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    public static func resolve(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for identifier in preferredLanguages {
            let normalized = identifier.lowercased()
            if normalized.hasPrefix("zh") {
                return .simplifiedChinese
            }
            if normalized.hasPrefix("en") {
                return .english
            }
        }
        return .english
    }
}

enum L10n {
    private static let table: [String: (en: String, zh: String)] = [
        "app.unknown": ("Unknown App", "未知应用"),
        "app.tooltip.default": ("NotchBar", "NotchBar"),
        "app.tooltip.hotkey": ("NotchBar (⌥⌘B)", "NotchBar（⌥⌘B）"),
        "menu.no_blocked": ("No hidden icons detected", "暂未发现被遮挡的图标"),
        "menu.blocked_header": ("Hidden or Off-Screen (%d)", "被遮挡或未显示（%d）"),
        "menu.visible_submenu": ("Other Menu Bar Apps (%d)", "其他顶部栏应用（%d）"),
        "menu.scan_failed": ("Unable to read menu bar — please reopen", "暂时无法读取顶部栏，请重新打开"),
        "menu.item_numbered": ("%@ (%d)", "%@（%d）"),
        "menu.item_open_window": ("%@ — Open Window", "%@　打开窗口"),
        "menu.item_tooltip_menu": ("Click to open menu", "点击打开菜单"),
        "menu.item_tooltip_menu_quit": ("Click to open menu · Hold ⌥ to quit", "点击打开菜单 · 按住 ⌥ 可退出"),
        "menu.item_tooltip_window": ("Click to open app window", "点击打开应用窗口"),
        "menu.quit_app": ("Quit %@", "退出 %@"),
        "menu.grant_accessibility": ("Grant Accessibility Access…", "授权辅助功能以打开菜单…"),
        "menu.hotkey_unavailable": ("Shortcut ⌥⌘B unavailable — check conflicts", "快捷键 ⌥⌘B 不可用，请检查冲突"),
        "menu.drag_hint": ("Hold ⌘ to drag this icon next to Control Center", "按住 ⌘ 可将本图标拖到控制中心旁"),
        "menu.option_quit_hint": ("Hold ⌥ to quit an app", "按住 ⌥ 可退出对应应用"),
        "menu.quit_self": ("Quit NotchBar", "退出 NotchBar"),
        "menu.version_tooltip": ("NotchBar %@", "NotchBar %@"),
        "spacing.read_failed": ("Could not safely read menu bar spacing", "无法安全读取顶部栏间距"),
        "spacing.compact": ("Compact Menu Bar Spacing (Global)", "紧凑顶部栏间距（全局）"),
        "spacing.compact_tooltip": (
            "Applies to all menu bar apps for the current user. Some apps require relaunching to take effect.",
            "影响本机当前用户的所有顶部栏应用，部分应用重启后生效"
        ),
        "spacing.external": ("Compact Spacing (External Setting)", "紧凑间距（已有外部设置）"),
        "spacing.restore_keeping_external": ("Restore Spacing (Keep External Changes)", "恢复间距（保留外部修改）"),
        "spacing.kept_external": ("Kept spacing changes made by another tool", "已保留其他工具修改的间距"),
        "spacing.stale": ("Spacing settings changed — please try again", "间距设置已变化，请重新选择"),
        "spacing.failed": ("Could not update menu bar spacing", "未能完成间距调整，请检查设置"),
        "login.requires_bundle": ("Open NotchBar.app to configure Launch at Login", "打开应用包后可设置自动启动"),
        "login.title": ("Launch at Login", "登录时自动启动"),
        "login.approve": ("Approve Launch at Login in System Settings…", "前往系统设置批准自动启动…"),
        "login.unavailable": ("Launch at Login Unavailable", "自动启动暂不可用"),
        "login.stale": ("Login item changed — please try again", "登录项已变化，请重新选择"),
        "login.needs_approval": ("Please approve Launch at Login in System Settings", "请前往系统设置批准自动启动"),
        "login.failed": ("Could not update Launch at Login", "自动启动设置失败，请检查登录项"),
        "trigger.changed": ("App or icon moved — please try again", "应用或图标位置已变，请重新选择"),
        "trigger.needs_access": ("Accessibility access is required to open this menu", "此应用需要辅助功能权限才能打开菜单"),
        "trigger.uncertain": ("App did not respond in time — check if its menu opened", "应用未及时响应，请先检查菜单是否已打开"),
        "trigger.cannot_open_window": ("Could not open window for %@", "无法打开 %@ 的窗口"),
        "trigger.cannot_activate": ("Could not activate %@", "无法激活 %@"),
        "trigger.unsupported": ("This app does not support opening its menu directly", "此应用暂不支持直接打开菜单"),
        "trigger.cannot_quit": ("Could not ask %@ to quit", "无法请求退出 %@")
    ]

    static var allKeys: [String] { Array(table.keys).sorted() }

    static func text(_ key: String, language: AppLanguage? = nil) -> String {
        if let language {
            return fallback(key, language: language)
        }
        let defaultText = fallback(key, language: AppLanguage.resolve())
        let localized = Bundle.main.localizedString(forKey: key, value: defaultText, table: nil)
        return localized == key ? defaultText : localized
    }

    static func fallback(_ key: String, language: AppLanguage) -> String {
        guard let entry = table[key] else { return key }
        return language == .simplifiedChinese ? entry.zh : entry.en
    }

    static func format(_ key: String, language: AppLanguage? = nil, _ args: CVarArg...) -> String {
        let template = text(key, language: language)
        return String(format: template, locale: Locale(identifier: (language ?? AppLanguage.resolve()).rawValue), arguments: args)
    }

    static var unknownApp: String { text("app.unknown") }
    static var tooltipDefault: String { text("app.tooltip.default") }
    static var tooltipHotkey: String { text("app.tooltip.hotkey") }
    static var noBlockedIcons: String { text("menu.no_blocked") }
    static func blockedHeader(_ count: Int) -> String { format("menu.blocked_header", count) }
    static func visibleSubmenu(_ count: Int) -> String { format("menu.visible_submenu", count) }
    static var scanFailed: String { text("menu.scan_failed") }
    static func numberedItem(_ name: String, index: Int) -> String { format("menu.item_numbered", name, index) }
    static func openWindowLabel(_ title: String) -> String { format("menu.item_open_window", title) }
    static var itemTooltipMenu: String { text("menu.item_tooltip_menu") }
    static var itemTooltipMenuQuit: String { text("menu.item_tooltip_menu_quit") }
    static var itemTooltipWindow: String { text("menu.item_tooltip_window") }
    static func quitApp(_ name: String) -> String { format("menu.quit_app", name) }
    static var grantAccessibility: String { text("menu.grant_accessibility") }
    static var hotkeyUnavailable: String { text("menu.hotkey_unavailable") }
    static var dragHint: String { text("menu.drag_hint") }
    static var optionQuitHint: String { text("menu.option_quit_hint") }
    static var quitSelf: String { text("menu.quit_self") }
    static func versionTooltip(_ version: String) -> String { format("menu.version_tooltip", version) }

    static var spacingReadFailed: String { text("spacing.read_failed") }
    static var compactSpacing: String { text("spacing.compact") }
    static var compactSpacingTooltip: String { text("spacing.compact_tooltip") }
    static var compactSpacingExternal: String { text("spacing.external") }
    static var restoreSpacingKeepingExternal: String { text("spacing.restore_keeping_external") }
    static var keptExternalSpacing: String { text("spacing.kept_external") }
    static var spacingStale: String { text("spacing.stale") }
    static var spacingFailed: String { text("spacing.failed") }

    static var loginRequiresBundle: String { text("login.requires_bundle") }
    static var launchAtLogin: String { text("login.title") }
    static var approveLogin: String { text("login.approve") }
    static var loginUnavailable: String { text("login.unavailable") }
    static var loginStale: String { text("login.stale") }
    static var loginNeedsApproval: String { text("login.needs_approval") }
    static var loginFailed: String { text("login.failed") }

    static var targetChanged: String { text("trigger.changed") }
    static var needsAccess: String { text("trigger.needs_access") }
    static var appUncertain: String { text("trigger.uncertain") }
    static func cannotOpenWindow(_ name: String) -> String { format("trigger.cannot_open_window", name) }
    static func cannotActivate(_ name: String) -> String { format("trigger.cannot_activate", name) }
    static var menuUnsupported: String { text("trigger.unsupported") }
    static func cannotQuit(_ name: String) -> String { format("trigger.cannot_quit", name) }
}
