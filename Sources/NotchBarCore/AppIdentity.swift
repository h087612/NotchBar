import Foundation

public enum AppIdentity {
    public static let defaultBundleIdentifier = "com.local.NotchBar"
    public static let fallbackVersion = "2.1.0"

    public static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? defaultBundleIdentifier
    }

    public static var marketingVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            .flatMap { $0.isEmpty ? nil : $0 } ?? fallbackVersion
    }

    public static func isSelf(bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return bundleID == bundleIdentifier || bundleID == defaultBundleIdentifier
    }
}
