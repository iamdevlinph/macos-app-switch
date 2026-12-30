import XCTest
@testable import QuickSwitch

final class WindowCycleTests: XCTestCase {
    func testTwoWindowsAlternate() {
        var cycle = WindowCycle<Int>(same: ==)
        XCTAssertEqual(cycle.action(windows: [1, 2]) { $0 == 1 }, .raise(2))
        XCTAssertEqual(cycle.action(windows: [2, 1]) { $0 == 2 }, .raise(1))
    }

    func testFrontToBackReorderingStillVisitsEveryWindowAndWraps() {
        var cycle = WindowCycle<Int>(same: ==)
        XCTAssertEqual(cycle.action(windows: [1, 2, 3]) { $0 == 1 }, .raise(2))
        XCTAssertEqual(cycle.action(windows: [2, 1, 3]) { $0 == 2 }, .raise(3))
        XCTAssertEqual(cycle.action(windows: [3, 2, 1]) { $0 == 3 }, .raise(1))
        XCTAssertEqual(cycle.action(windows: [1, 3, 2]) { $0 == 1 }, .raise(2))
    }

    func testTracksFocusChangesAndNewOrRemovedWindows() {
        var cycle = WindowCycle<Int>(same: ==)
        XCTAssertEqual(cycle.action(windows: [1, 2, 3]) { $0 == 1 }, .raise(2))
        // The user selected 3 directly, then closed 2 and opened 4.
        XCTAssertEqual(cycle.action(windows: [3, 4, 1]) { $0 == 3 }, .raise(4))
        XCTAssertEqual(cycle.action(windows: [4, 1, 3]) { $0 == 4 }, .raise(1))
        // Minimized windows leave the list and can return on restore.
        XCTAssertEqual(cycle.action(windows: [1]) { $0 == 1 }, .hide)
        XCTAssertEqual(cycle.action(windows: [3, 1]) { $0 == 1 }, .raise(3))
    }

    func testEmptyWindowListDoesNotCountAsASingleWindow() {
        var cycle = WindowCycle<Int>(same: ==)
        XCTAssertEqual(cycle.action(windows: []) { _ in false }, .unavailable)
        XCTAssertEqual(cycle.action(windows: [1, 2]) { $0 == 1 }, .raise(2))
        XCTAssertEqual(cycle.action(windows: []) { _ in false }, .unavailable)
    }

    func testSingleWindowKeepsHideBehavior() {
        var cycle = WindowCycle<Int>(same: ==)
        XCTAssertEqual(cycle.action(windows: [1, 1]) { $0 == 1 }, .hide)
        XCTAssertEqual(cycle.action(windows: [1]) { $0 == 1 }, .hide)
    }

    func testUnknownFocusDoesNotHideMultipleWindows() {
        var cycle = WindowCycle<Int>(same: ==)
        XCTAssertEqual(cycle.action(windows: [1, 2]) { _ in false }, .unavailable)
    }

    func testUsesCurrentHandlesForTheSameWindowIdentity() {
        var cycle = WindowCycle<String>(same: { $0.first == $1.first })
        XCTAssertEqual(cycle.action(windows: ["A1", "B1"]) { $0 == "A1" }, .raise("B1"))
        XCTAssertEqual(cycle.action(windows: ["B2", "A2"]) { $0 == "B2" }, .raise("A2"))
    }
}
