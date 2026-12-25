import Foundation
import XCTest
@testable import NotchBarCore

final class LocalizationTests: XCTestCase {
    func testLanguageResolutionDefaultsAndChineseVariants() {
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["zh-Hans-CN", "en-US"]), .simplifiedChinese)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["zh-Hant-TW"]), .simplifiedChinese)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["en-US", "zh-Hans-CN"]), .english)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["ja-JP", "fr-FR"]), .english)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: []), .english)
    }

    func testAllLocalizationKeysExistAndAreNonEmptyInBothLanguages() {
        XCTAssertFalse(L10n.allKeys.isEmpty)
        for key in L10n.allKeys {
            for language in AppLanguage.allCases {
                let value = L10n.text(key, language: language)
                XCTAssertFalse(value.isEmpty, "Empty localization for \(key) in \(language.rawValue)")
                XCTAssertNotEqual(value, key, "Unresolved key \(key) in \(language.rawValue)")
            }
        }
    }

    func testParameterizedFormattingInBothLanguages() {
        XCTAssertEqual(L10n.format("menu.blocked_header", language: .english, 3), "Hidden or Off-Screen (3)")
        XCTAssertEqual(L10n.format("menu.blocked_header", language: .simplifiedChinese, 3), "被遮挡或未显示（3）")
        XCTAssertEqual(L10n.format("menu.item_open_window", language: .english, "WeChat"), "WeChat — Open Window")
        XCTAssertEqual(L10n.format("menu.item_open_window", language: .simplifiedChinese, "微信"), "微信　打开窗口")
    }

    func testResourceStringsFilesStayInSyncWithCodeTable() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let expectedKeys = Set(L10n.allKeys)

        for lang in ["en", "zh-Hans"] {
            let url = packageRoot.appendingPathComponent("Resources/\(lang).lproj/Localizable.strings")
            let raw = try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String], "Failed to parse \(url.path)")
            let fileKeys = Set(raw.keys)
            XCTAssertEqual(fileKeys, expectedKeys, "Key mismatch in \(lang).lproj/Localizable.strings")
            for (key, value) in raw {
                let expectedLanguage: AppLanguage = lang == "zh-Hans" ? .simplifiedChinese : .english
                XCTAssertEqual(value, L10n.fallback(key, language: expectedLanguage),
                               "Drift for \(key) in \(lang).lproj/Localizable.strings")
            }
        }
    }
}
