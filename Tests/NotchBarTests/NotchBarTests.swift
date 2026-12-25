import XCTest
import CoreGraphics
@testable import NotchBarCore

final class NotchBarTests: XCTestCase {
    private let notchGeometry = ScreenNotchGeometry(
        cgScreenBounds: CGRect(x: 0, y: 0, width: 1352, height: 878),
        menuBarHeight: 34,
        hasNotch: true,
        notchMinX: 593,
        notchMaxX: 759
    )

    func testDetectsOccludedAppsBehindNotch() {
        let wechat = NotchDetector.classify(
            pid: 32107,
            selfPID: 99999,
            ownerName: "微信",
            bundleID: "com.tencent.xinWeChat",
            bounds: CGRect(x: 745, y: 0, width: 56, height: 34),
            isOnScreen: false,
            geometry: notchGeometry
        )
        XCTAssertEqual(wechat, .blockedByNotch)

        let chatGPT = NotchDetector.classify(
            pid: 35825,
            selfPID: 99999,
            ownerName: "ChatGPT",
            bundleID: "com.openai.chat",
            bounds: CGRect(x: 635, y: 0, width: 38, height: 34),
            isOnScreen: false,
            geometry: notchGeometry
        )
        XCTAssertEqual(chatGPT, .blockedByNotch)
    }

    func testClassifiesVisibleThirdPartyApps() {
        let clash = NotchDetector.classify(
            pid: 9603,
            selfPID: 99999,
            ownerName: "ClashX",
            bundleID: "com.west2online.ClashX",
            bounds: CGRect(x: 883, y: 0, width: 88, height: 34),
            isOnScreen: true,
            geometry: notchGeometry
        )
        XCTAssertEqual(clash, .visible)
    }

    func testFiltersOutSystemSelfAndPlaceholders() {
        // System Control Center
        XCTAssertNil(NotchDetector.classify(
            pid: 680,
            selfPID: 99999,
            ownerName: "控制中心",
            bundleID: "com.apple.controlcenter",
            bounds: CGRect(x: 1195, y: 0, width: 159, height: 34),
            isOnScreen: true,
            geometry: notchGeometry
        ))

        // Unpositioned 0-origin off-screen placeholder
        XCTAssertNil(NotchDetector.classify(
            pid: 34019,
            selfPID: 99999,
            ownerName: "WPS Office Service",
            bundleID: "com.kingsoft.wpsoffice.mac",
            bounds: CGRect(x: 0, y: 0, width: 32, height: 34),
            isOnScreen: false,
            geometry: notchGeometry
        ))

        // Self PID
        XCTAssertNil(NotchDetector.classify(
            pid: 99999,
            selfPID: 99999,
            ownerName: "NotchBar",
            bundleID: "com.local.NotchBar",
            bounds: CGRect(x: 800, y: 0, width: 24, height: 34),
            isOnScreen: true,
            geometry: notchGeometry
        ))
    }
}
