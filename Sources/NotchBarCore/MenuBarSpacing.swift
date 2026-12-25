import Foundation

typealias SpacingValues = [String: Int]

/// The original dictionary stores only keys that actually existed, including an empty dictionary.
protocol SpacingStore {
    func snapshot() -> MenuBarSpacing?
    func saveOriginal(_ values: SpacingValues?) -> Bool
    func write(_ values: SpacingValues, keys: [String]) -> Bool
}

struct MenuBarSpacing: Equatable {
    static let keys = ["NSStatusItemSpacing", "NSStatusItemSelectionPadding"]
    static let compact = Dictionary(uniqueKeysWithValues: keys.map { ($0, 6) })
    let current: SpacingValues
    let original: SpacingValues?

    var enabled: Bool { current == Self.compact }
    var canToggle: Bool { original != nil || !enabled }

    enum Result: Equatable {
        case applied, keptExternalChanges, stale, failed
    }

    /// Undo only values that are still ours. Never delete somebody else's customization.
    func toggle(in store: SpacingStore) -> Result {
        guard canToggle, store.snapshot() == self else { return .stale }
        let turningOn = original == nil
        var target = original ?? Self.compact
        if let original {
            for key in Self.keys where current[key] != Self.compact[key] {
                target[key] = current[key]
            }
            if target == current {
                return store.saveOriginal(nil) ? (target == original ? .applied : .keptExternalChanges) : .failed
            }
        } else if !store.saveOriginal(current) {
            return .failed
        }

        let changed = Self.keys.filter { target[$0] != current[$0] }
        // Recheck after persisting the backup. A stale menu must not overwrite a newer choice.
        guard let verified = store.snapshot(), verified.original == (original ?? current) else { return .failed }
        guard verified.current == current else {
            if turningOn { _ = store.saveOriginal(nil) }
            return .stale
        }
        let success = store.write(target, keys: changed)
        let after = store.snapshot()?.current
        guard success, after == target else {
            if let after {
                let written = changed.filter { after[$0] == target[$0] }
                let restored = written.isEmpty || store.write(current, keys: written)
                if turningOn, restored, store.snapshot()?.current == current { _ = store.saveOriginal(nil) }
            }
            return .failed
        }
        if let original {
            guard store.saveOriginal(nil) else { return .failed }
            if target != original { return .keptExternalChanges }
        }
        return .applied
    }
}

/// Native, current-user/current-host preferences. Reading the menu never starts a subprocess.
struct HostSpacingStore: SpacingStore {
    private let backupKey = "NotchBar.OriginalStatusItemSpacing.v1" as CFString

    static func values(_ raw: [String: Any]) -> SpacingValues? {
        var result: SpacingValues = [:]
        for (key, value) in raw {
            guard MenuBarSpacing.keys.contains(key), let number = value as? NSNumber,
                  CFGetTypeID(number) != CFBooleanGetTypeID(), !CFNumberIsFloatType(number),
                  let integer = number as? Int else { return nil }
            result[key] = integer
        }
        return result
    }

    func snapshot() -> MenuBarSpacing? {
        let global = CFPreferencesCopyMultiple(MenuBarSpacing.keys as CFArray, kCFPreferencesAnyApplication,
                                               kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
        guard let raw = global as? [String: Any], let current = Self.values(raw) else { return nil }
        var original: SpacingValues?
        if let saved = CFPreferencesCopyValue(backupKey, kCFPreferencesCurrentApplication,
                                              kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) {
            guard let dictionary = saved as? [String: Any], let parsed = Self.values(dictionary) else { return nil }
            original = parsed
        }
        return MenuBarSpacing(current: current, original: original)
    }

    func saveOriginal(_ values: SpacingValues?) -> Bool {
        CFPreferencesSetValue(backupKey, values as NSDictionary?, kCFPreferencesCurrentApplication,
                              kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
        return CFPreferencesSynchronize(kCFPreferencesCurrentApplication, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
    }

    func write(_ values: SpacingValues, keys: [String]) -> Bool {
        let set = values.filter { keys.contains($0.key) }
        let remove = keys.filter { values[$0] == nil }
        CFPreferencesSetMultiple(set as CFDictionary, remove as CFArray, kCFPreferencesAnyApplication,
                                 kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
        return CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
    }
}
