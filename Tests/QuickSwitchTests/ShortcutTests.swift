import AppKit
import Carbon.HIToolbox
import XCTest
@testable import QuickSwitch

final class ShortcutTests: XCTestCase {
    private let dock = (1...12).map { URL(fileURLWithPath: "/Applications/App\($0).app") }
    private let optionOne = Shortcut(code: kVK_ANSI_1, modifiers: .option, label: "1")

    func testNumberingAndTenthPosition() {
        let plan = ShortcutPlan(dock: dock, modifiers: .option, manual: [])
        let zero = KeyChord(code: UInt32(kVK_ANSI_0), modifiers: .option)
        XCTAssertEqual(plan.targets.count, 10)
        XCTAssertEqual(plan.targets[optionOne.chord]?.url, dock[0])
        XCTAssertEqual(plan.targets[zero]?.url, dock[9])
        XCTAssertEqual(plan.targets[zero]?.shortcut.display, "⌥0")
        XCTAssertEqual(Set(plan.targets.values.map(\.url)), Set(dock.prefix(10)))
    }

    func testDockAndManualShortcutsShareTheActiveWindowPolicy() throws {
        let manual = Shortcut(code: kVK_ANSI_E, modifiers: .option, label: "E")
        let plan = ShortcutPlan(dock: dock, modifiers: .option,
                                manual: [AppBinding(url: dock[0], shortcut: manual)])
        for chord in [optionOne.chord, manual.chord] {
            let target = try XCTUnwrap(plan.targets[chord])
            XCTAssertEqual(target.action(frontURL: dock[1], frontBundleID: nil, canCycle: true), .open)
            XCTAssertEqual(target.action(frontURL: dock[0], frontBundleID: nil, canCycle: false), .hide)
            XCTAssertEqual(target.action(frontURL: dock[0], frontBundleID: nil, canCycle: true), .cycle)
        }
    }

    func testReorderPreservesChordsAndChangesTargets() {
        let first = ShortcutPlan(dock: [dock[0], dock[1]], modifiers: .option, manual: [])
        let moved = ShortcutPlan(dock: [dock[1], dock[0]], modifiers: .option, manual: [])
        XCTAssertEqual(Set(first.targets.keys), Set(moved.targets.keys))
        XCTAssertEqual(moved.targets[optionOne.chord]?.url, dock[1])
    }

    func testRemovingModifiersLeavesOnlyAssignedManualShortcuts() {
        let finder = AppBinding.finder
        let plan = ShortcutPlan(dock: dock, modifiers: [], manual: [finder, AppBinding(url: dock[0])])
        XCTAssertEqual(plan.targets.count, 1)
        XCTAssertEqual(plan.targets.values.first?.shortcut.display, "⌥E")
    }

    func testManualOverrideByPhysicalKeySurvivesDifferentLabels() {
        let sameKey = Shortcut(code: kVK_ANSI_1, modifiers: .option, label: "&")
        let manual = AppBinding(url: dock[11], shortcut: sameKey)
        let plan = ShortcutPlan(dock: dock, modifiers: .option, manual: [manual])
        XCTAssertEqual(plan.overrides, ["⌥1"])
        XCTAssertEqual(plan.targets[optionOne.chord]?.url, manual.url)
        XCTAssertEqual(plan.targets.count, 10)
        let cleared = ShortcutPlan(dock: dock, modifiers: .option, manual: [])
        XCTAssertEqual(cleared.targets[optionOne.chord]?.url, dock[0])
    }

    func testModifierMaskDiscardsUnrelatedFlags() {
        let keys = Modifiers.from([.control, .option, .shift, .command, .capsLock, .numericPad])
        XCTAssertEqual(keys.symbols, "⌃⌥⇧⌘")
        XCTAssertEqual(Modifiers.from([.capsLock, .function]), [])
        let plan = ShortcutPlan(dock: [dock[0]], modifiers: [.command, .shift], manual: [])
        XCTAssertEqual(plan.targets.values.first?.shortcut.display, "⇧⌘1")
    }

    func testListShowsOneEffectiveDestinationPerKeyAndKeepsDockOrder() {
        let replacement = AppBinding(url: dock[11], shortcut: optionOne)
        let finder = AppBinding.finder
        let plan = ShortcutPlan(dock: dock, modifiers: .option,
                                manual: [finder, replacement, AppBinding(url: dock[10])])
        XCTAssertEqual(plan.dockTargets.map(\.shortcut.label), "1234567890".map { String($0) })
        XCTAssertEqual(plan.dockTargets.first?.url, dock[11])
        XCTAssertEqual(plan.dockTargets.first?.replacedDockApp, dock[0])
        XCTAssertEqual(plan.manualTargets.map(\.url), [finder.url])
        let listed = plan.dockTargets + plan.manualTargets
        XCTAssertEqual(listed.count, plan.targets.count)
        for entry in listed {
            XCTAssertEqual(plan.targets[entry.shortcut.chord]?.url, entry.url)
        }
    }

    func testPauseReleasesKeysAndResumeUsesTheLatestAssignments() {
        let finder = AppBinding.finder
        var session = ShortcutSession()
        session.plan = ShortcutPlan(dock: [dock[0], dock[1]], modifiers: .option, manual: [finder])
        XCTAssertEqual(session.keysToRegister.count, 3)
        XCTAssertEqual(session.target(for: optionOne.chord)?.url, dock[0])
        session.paused = true
        XCTAssertTrue(session.keysToRegister.isEmpty)
        XCTAssertNil(session.target(for: optionOne.chord))

        // An edit or wake-up refresh during a pause must not reclaim any keys.
        session.plan = ShortcutPlan(dock: [dock[1], dock[0]], modifiers: .option, manual: [])
        XCTAssertTrue(session.keysToRegister.isEmpty)
        XCTAssertNil(session.target(for: optionOne.chord))
        XCTAssertEqual(session.plan.dockTargets.first?.url, dock[1])
        session.paused = false
        XCTAssertEqual(session.keysToRegister.count, 2)
        XCTAssertEqual(session.target(for: optionOne.chord)?.url, dock[1])
        XCTAssertFalse(ShortcutSession().paused)
    }

    func testUserSettingsRoundTrip() throws {
        let original = [AppBinding.finder, AppBinding(url: dock[0], shortcut: optionOne)]
        let data = try JSONEncoder().encode(original)
        XCTAssertEqual(try JSONDecoder().decode([AppBinding].self, from: data), original)
    }
}
