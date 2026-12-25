import AppKit
import XCTest
@testable import NotchBarCore

final class DetectionAndActionTests: XCTestCase {
    private let builtin = ScreenNotchGeometry(
        cgScreenBounds: CGRect(x: 0, y: 0, width: 1352, height: 878),
        menuBarHeight: 35, hasNotch: true, notchMinX: 593, notchMaxX: 759
    )

    private func classify(_ x: CGFloat, _ flag: Bool?, y: CGFloat = 0, width: CGFloat = 56,
                          screen: ScreenNotchGeometry? = nil, adjacent: Bool = false) -> StatusItemVisibility? {
        NotchDetector.classify(pid: 42, selfPID: 43, ownerName: "微信", bundleID: "com.tencent.xinWeChat",
                               bounds: CGRect(x: x, y: y, width: width, height: 34), isOnScreen: flag,
                               geometry: screen ?? builtin, nextToVisible: adjacent)
    }

    private func record(id: UInt32 = 12, pid: Int32 = 42, x: CGFloat = 760, onScreen: Bool? = nil) -> [String: Any] {
        let rect = CGRect(x: x, y: 0, width: 56, height: 34)
        var row: [String: Any] = [
            kCGWindowNumber as String: id, kCGWindowOwnerPID as String: pid,
            kCGWindowLayer as String: StatusWindow.level, kCGWindowBounds as String: rect.dictionaryRepresentation
        ]
        if let onScreen { row[kCGWindowIsOnscreen as String] = onScreen }
        return row
    }

    func testWeChatWithOmittedFlagOnePointPastNotch() throws {
        let window = try XCTUnwrap(StatusWindow(record()))
        XCTAssertNil(window.onScreen)
        XCTAssertEqual(classify(window.bounds.minX, window.onScreen), .unconfirmed)
        XCTAssertEqual(classify(745, false), .blockedByNotch)
        XCTAssertEqual(classify(754, nil, width: 62), .blockedByNotch)
        XCTAssertEqual(classify(760, false), .unconfirmed)
        XCTAssertEqual(classify(760, true), .visible)
    }

    func testNoGapAtNotchBoundary() {
        for x in 745...761 {
            for flag: Bool? in [nil, false, true] {
                XCTAssertNotNil(classify(CGFloat(x), flag))
            }
        }
        XCTAssertEqual(classify(759, nil), .unconfirmed)
        XCTAssertEqual(classify(757, true), .visible)
        XCTAssertEqual(classify(756, true), .blockedByNotch)
    }

    func testHiddenItemConnectedToVisibleRowWithoutAdmittingUnrelatedWindows() {
        XCTAssertEqual(classify(785, nil, adjacent: true), .unconfirmed)
        XCTAssertEqual(classify(785, false, adjacent: true), .unconfirmed)
        XCTAssertNil(classify(850, nil))
        XCTAssertNil(classify(850, false))
        XCTAssertNil(classify(0, nil, adjacent: true))
        XCTAssertNil(classify(0, false))
        XCTAssertNil(classify(725, nil, y: 624))
        XCTAssertNil(classify(885, true, width: 480))
    }

    func testHorizontallyAlignedNeighborsAreExcluded() {
        for flag: Bool? in [true, false, nil] {
            XCTAssertNil(classify(-210, flag))
            XCTAssertNil(classify(1390, flag))
        }
        let other = ScreenNotchGeometry(cgScreenBounds: CGRect(x: -1920, y: 0, width: 1920, height: 1080),
                                        menuBarHeight: 24, hasNotch: false, notchMinX: 0, notchMaxX: 0)
        XCTAssertEqual(classify(-210, true, screen: other), .visible)
        XCTAssertNil(classify(816, true, screen: other))
        XCTAssertNil(classify(-1920, nil, screen: other))
        XCTAssertEqual(classify(-1940, nil, screen: other), .unconfirmed)
    }

    func testOffsetAndVerticalDisplayUseGlobalCoordinates() {
        let offset = ScreenNotchGeometry(cgScreenBounds: CGRect(x: 1920, y: -40, width: 1352, height: 878),
                                         menuBarHeight: 35, hasNotch: true, notchMinX: 593, notchMaxX: 759)
        XCTAssertNil(classify(2680, nil, y: 0, screen: offset))
        XCTAssertEqual(classify(2680, nil, y: -40, screen: offset), .unconfirmed)
        XCTAssertEqual(classify(2736, true, y: -40, screen: offset), .visible)
    }

    func testRejectsInvalidRecords() {
        XCTAssertNil(StatusWindow([:]))
        XCTAssertNil(StatusWindow(record(id: 0)))
        XCTAssertNil(StatusWindow(record(pid: 0)))
        var wrongLayer = record()
        wrongLayer[kCGWindowLayer as String] = 0
        XCTAssertNil(StatusWindow(wrongLayer))
    }

    func testOwnerNameFallbackOnlyWhenBundleUnknown() {
        XCTAssertTrue(NotchDetector.isSystemItem(bundleID: nil, ownerName: "控制中心"))
        XCTAssertFalse(NotchDetector.isSystemItem(bundleID: "org.example.thirdparty", ownerName: "Spotlight"))
    }

    func testRejectsStaleCoordinatesAndChangedTarget() throws {
        let item = MenuBarAppItem(windowID: 12, pid: 42, ownerName: "Test", displayName: "Test", bundleID: "example",
                                  bounds: CGRect(x: 760, y: 0, width: 56, height: 34), visibility: .visible)
        XCTAssertTrue(try XCTUnwrap(StatusWindow(record())).matches(item))
        XCTAssertFalse(try XCTUnwrap(StatusWindow(record(id: 13))).matches(item))
        XCTAssertFalse(try XCTUnwrap(StatusWindow(record(pid: 55))).matches(item))
        XCTAssertFalse(try XCTUnwrap(StatusWindow(record(x: 763))).matches(item))
        XCTAssertNil(item.liveApplication)
        XCTAssertEqual(AppTrigger.quit(item), AppTrigger.changed)
    }

    func testUncertainRegularAppAlwaysUsesWindow() {
        for trusted in [true, false] {
            for post in [true, false] {
                XCTAssertEqual(AppTrigger.action(for: .unconfirmed, regular: true, trusted: trusted, canPost: post), .openWindow)
            }
        }
    }

    func testHiddenApplicationsNeverGetSyntheticClicks() {
        for state in [StatusItemVisibility.unconfirmed, .blockedByNotch] {
            XCTAssertEqual(AppTrigger.action(for: state, regular: false, trusted: false, canPost: true), .requestAccess)
            XCTAssertEqual(AppTrigger.action(for: state, regular: false, trusted: true, canPost: true), .accessibility)
        }
        XCTAssertEqual(AppTrigger.action(for: .visible, regular: true, trusted: false, canPost: false), .openWindow)
        XCTAssertEqual(AppTrigger.action(for: .visible, regular: false, trusted: true, canPost: true), .accessibility)
        XCTAssertEqual(AppTrigger.action(for: .visible, regular: false, trusted: false, canPost: true), .click)
    }

    func testAXMatchingChecksBothAxesAndRejectsAmbiguity() {
        let rect = CGRect(x: 800, y: 0, width: 32, height: 34)
        let hit = CGPoint(x: 803, y: 2)
        XCTAssertEqual(AppTrigger.matchingExtra([nil, hit, CGPoint(x: 832, y: 1)], in: rect), 1)
        XCTAssertNil(AppTrigger.matchingExtra([hit, hit], in: rect))
        XCTAssertNil(AppTrigger.matchingExtra([nil, nil], in: rect))
        XCTAssertNil(AppTrigger.matchingExtra([CGPoint(x: 803, y: -110)], in: rect))
        XCTAssertNil(AppTrigger.matchingExtra([CGPoint(x: 950, y: 3)], in: rect))
        XCTAssertNil(AppTrigger.matchingExtra([], in: rect))
    }

    func testScreenHitTestIncludesTopAndOuterDisplayEdges() {
        let frames = [
            CGRect(x: 0, y: 0, width: 1512, height: 982),
            CGRect(x: 1512, y: 0, width: 1920, height: 1080)
        ]
        XCTAssertEqual(ScreenNotchGeometry.screenIndex(containing: CGPoint(x: 700, y: 982), in: frames), 0)
        XCTAssertEqual(ScreenNotchGeometry.screenIndex(containing: CGPoint(x: 1512, y: 500), in: frames), 1)
        XCTAssertEqual(ScreenNotchGeometry.screenIndex(containing: CGPoint(x: 3432, y: 1080), in: frames), 1)
        XCTAssertNil(ScreenNotchGeometry.screenIndex(containing: CGPoint(x: -5, y: 500), in: frames))
    }

    func testTransitiveHiddenAdjacencyAndSnapshotPipeline() throws {
        let nonNotch = ScreenNotchGeometry(
            cgScreenBounds: CGRect(x: 0, y: 0, width: 1440, height: 900),
            menuBarHeight: 24, hasNotch: false, notchMinX: 0, notchMaxX: 0
        )
        let windows = try [
            XCTUnwrap(StatusWindow(record(id: 1, pid: 101, x: 900, onScreen: true))),
            XCTUnwrap(StatusWindow(record(id: 2, pid: 102, x: 844, onScreen: nil))),
            XCTUnwrap(StatusWindow(record(id: 3, pid: 103, x: 788, onScreen: false))),
            XCTUnwrap(StatusWindow(record(id: 4, pid: 104, x: 500, onScreen: false))),
            XCTUnwrap(StatusWindow(record(id: 5, pid: 105, x: 956, onScreen: true)))
        ]
        let apps: [pid_t: NotchDetector.AppProcessInfo] = [
            101: .init(bundleID: "com.example.vis", localizedName: "VisibleApp", isTerminated: false, application: nil),
            102: .init(bundleID: "com.example.h1", localizedName: "HiddenOne", isTerminated: false, application: nil),
            103: .init(bundleID: "com.example.h2", localizedName: "HiddenTwo", isTerminated: false, application: nil),
            104: .init(bundleID: "com.example.detached", localizedName: "Detached", isTerminated: false, application: nil),
            105: .init(bundleID: AppIdentity.defaultBundleIdentifier, localizedName: "NotchBar", isTerminated: false, application: nil)
        ]

        let snap = NotchDetector.snapshot(windows, geometry: nonNotch, selfPID: 999) { apps[$0] }
        XCTAssertEqual(snap.visible.map(\.displayName), ["VisibleApp"])
        XCTAssertEqual(snap.blocked.map(\.displayName), ["HiddenOne", "HiddenTwo"])
        XCTAssertTrue(snap.blocked.allSatisfy { $0.visibility == .unconfirmed })
    }

    func testPreferredAXActionsHonorsAdvertisedActions() {
        XCTAssertEqual(AppTrigger.preferredAXActions(advertised: nil), [kAXPressAction, kAXShowMenuAction])
        XCTAssertEqual(AppTrigger.preferredAXActions(advertised: [kAXShowMenuAction]), [kAXShowMenuAction])
        XCTAssertEqual(AppTrigger.preferredAXActions(advertised: [kAXPressAction, kAXShowMenuAction]), [kAXPressAction, kAXShowMenuAction])
        XCTAssertEqual(AppTrigger.preferredAXActions(advertised: ["AXConfirm"]), [kAXPressAction, kAXShowMenuAction])
    }

    @MainActor func testHotkeyPopupPointHandlesEdgeIntersectionAndClamping() {
        let frame = CGRect(x: 0, y: 0, width: 1352, height: 878)
        let normalButton = CGRect(x: 1080, y: 844, width: 28, height: 35)
        let point = StatusBarController.hotkeyPopupPoint(
            screenFrame: frame, geometry: builtin, buttonWindowFrame: normalButton
        )
        XCTAssertEqual(point.x, 1080)
        XCTAssertEqual(point.y, 840)

        let farRightButton = CGRect(x: 1320, y: 844, width: 28, height: 35)
        let clamped = StatusBarController.hotkeyPopupPoint(
            screenFrame: frame, geometry: builtin, buttonWindowFrame: farRightButton
        )
        XCTAssertEqual(clamped.x, 1112)

        let occludedButton = CGRect(x: 700, y: 844, width: 28, height: 35)
        let fallback = StatusBarController.hotkeyPopupPoint(
            screenFrame: frame, geometry: builtin, buttonWindowFrame: occludedButton
        )
        XCTAssertEqual(fallback.x, 1112)
    }

    func testSelfBundleProtectionAndIdentity() {
        XCTAssertTrue(AppIdentity.isSelf(bundleID: AppIdentity.defaultBundleIdentifier))
        XCTAssertFalse(AppIdentity.isSelf(bundleID: "com.example.other"))
        XCTAssertFalse(AppIdentity.isSelf(bundleID: nil))
    }
}
