import XCTest
@testable import NotchBarCore

/// All mutating tests use this in-memory store. No writes to the user's defaults.
private final class MemorySpacing: SpacingStore {
    var global: SpacingValues
    var saved: SpacingValues?
    var failSaving = false
    var loseBackup = false
    var partialNextWrite = false
    var pretendSuccess = false
    var writes = 0

    init(_ values: SpacingValues) { global = values }
    var state: MenuBarSpacing { MenuBarSpacing(current: global, original: saved) }
    func snapshot() -> MenuBarSpacing? { state }
    func saveOriginal(_ values: SpacingValues?) -> Bool {
        guard !failSaving else { return false }
        if !loseBackup { saved = values }
        return true
    }
    func write(_ values: SpacingValues, keys: [String]) -> Bool {
        writes += 1
        for key in keys {
            global[key] = values[key]
            if partialNextWrite {
                partialNextWrite = false
                return pretendSuccess
            }
        }
        return true
    }
}

final class SpacingTests: XCTestCase {
    private let spacing = "NSStatusItemSpacing"
    private let padding = "NSStatusItemSelectionPadding"

    func testRoundTripPreservesMissingAndCustomKeys() {
        let originals: [SpacingValues] = [[:], [spacing: 7], [padding: 4], [spacing: 7, padding: 4],
                                          [spacing: 6, padding: 0], [spacing: 13, padding: 6]]
        for original in originals {
            let store = MemorySpacing(original)
            XCTAssertTrue(store.state.canToggle)
            XCTAssertEqual(store.state.toggle(in: store), .applied)
            XCTAssertEqual(store.saved, original)
            XCTAssertEqual(store.global, [spacing: 6, padding: 6])
            XCTAssertEqual(store.state.toggle(in: store), .applied)
            XCTAssertEqual(store.global, original)
            XCTAssertNil(store.saved)
        }
    }

    func testAlreadyCompactWithoutOurBackupIsProtected() {
        let store = MemorySpacing([spacing: 6, padding: 6])
        XCTAssertFalse(store.state.canToggle)
        XCTAssertEqual(store.state.toggle(in: store), .stale)
        XCTAssertEqual(store.writes, 0)
    }

    func testPreferencesChangedWhileMenuWasOpen() {
        let store = MemorySpacing([:])
        let menu = store.state
        store.global[padding] = 13
        XCTAssertEqual(menu.toggle(in: store), .stale)
        XCTAssertEqual(store.global, [padding: 13])
        XCTAssertEqual(store.writes, 0)
    }

    func testUndoKeepsChangesMadeByOtherApps() {
        let store = MemorySpacing([spacing: 14, padding: 3])
        XCTAssertEqual(store.state.toggle(in: store), .applied)
        store.global[padding] = 11
        XCTAssertEqual(store.state.toggle(in: store), .keptExternalChanges)
        XCTAssertEqual(store.global, [spacing: 14, padding: 11])
        XCTAssertNil(store.saved)
    }

    func testUndoDoesNotRecreateExternallyDeletedKeys() {
        let store = MemorySpacing([spacing: 12, padding: 3])
        XCTAssertEqual(store.state.toggle(in: store), .applied)
        store.global = [:]
        XCTAssertEqual(store.state.toggle(in: store), .keptExternalChanges)
        XCTAssertEqual(store.global, [:])
        XCTAssertEqual(store.writes, 1)
        XCTAssertNil(store.saved)
    }

    func testFailedBackupLeavesGlobalSettingsUntouched() {
        let store = MemorySpacing([spacing: 7])
        store.failSaving = true
        XCTAssertEqual(store.state.toggle(in: store), .failed)
        XCTAssertEqual(store.writes, 0)
        store.failSaving = false
        store.loseBackup = true
        XCTAssertNotEqual(store.state.toggle(in: store), .applied)
        XCTAssertEqual(store.writes, 0)
    }

    func testPartialWriteRollsBackEvenWhenWriterReportsSuccess() {
        for reported in [false, true] {
            let store = MemorySpacing([spacing: 7, padding: 4])
            store.partialNextWrite = true
            store.pretendSuccess = reported
            XCTAssertEqual(store.state.toggle(in: store), .failed)
            XCTAssertEqual(store.global, [spacing: 7, padding: 4])
            XCTAssertNil(store.saved)
        }
    }

    func testFailedRestoreCanBeRetried() {
        let store = MemorySpacing([padding: 3])
        XCTAssertEqual(store.state.toggle(in: store), .applied)
        store.partialNextWrite = true
        XCTAssertEqual(store.state.toggle(in: store), .failed)
        XCTAssertEqual(store.global, MenuBarSpacing.compact)
        XCTAssertEqual(store.saved, [padding: 3])
        XCTAssertEqual(store.state.toggle(in: store), .applied)
        XCTAssertEqual(store.global, [padding: 3])
    }

    func testUnsupportedTypesAreNeverCoercedOrDeleted() {
        XCTAssertNil(HostSpacingStore.values([spacing: "6"]))
        XCTAssertNil(HostSpacingStore.values([padding: true]))
        XCTAssertNil(HostSpacingStore.values([spacing: 6.0]))
        XCTAssertNil(HostSpacingStore.values(["unexpected": 1]))
        XCTAssertEqual(HostSpacingStore.values([padding: 7]), [padding: 7])
    }
}
