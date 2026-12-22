import Foundation
import XCTest
@testable import QuickSwitch

final class WindowCyclingPreferencesTests: XCTestCase {
    private func preferences() throws -> WindowCyclingPreferences {
        let suite = "QuickSwitchTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return WindowCyclingPreferences(defaults: defaults)
    }

    func testUntouchedInstallEnablesCyclingAndOffersAccessOnlyOnce() throws {
        let prefs = try preferences()
        XCTAssertTrue(prefs.enabled)
        XCTAssertTrue(prefs.takeInitialPrompt(hasAccess: false))
        let reopened = WindowCyclingPreferences(defaults: prefs.defaults)
        XCTAssertTrue(reopened.enabled)
        XCTAssertFalse(reopened.takeInitialPrompt(hasAccess: false))
        XCTAssertNil(prefs.defaults.object(forKey: "cycleWindows"))
    }

    func testExistingPermissionNeverTriggersAnInitialPrompt() throws {
        let prefs = try preferences()
        XCTAssertFalse(prefs.takeInitialPrompt(hasAccess: true))
        XCTAssertFalse(prefs.takeInitialPrompt(hasAccess: false))
    }

    func testPreservesBothSavedChoicesFromPreviousReleases() throws {
        for choice in [false, true] {
            let prefs = try preferences()
            prefs.defaults.set(choice, forKey: "cycleWindows")
            XCTAssertEqual(prefs.enabled, choice)
            XCTAssertFalse(prefs.takeInitialPrompt(hasAccess: false))
        }
    }

    func testSwitchingOffPersistsAfterRelaunch() throws {
        let prefs = try preferences()
        prefs.enabled = false
        let reopened = WindowCyclingPreferences(defaults: prefs.defaults)
        XCTAssertFalse(reopened.enabled)
        XCTAssertFalse(reopened.takeInitialPrompt(hasAccess: false))
    }
}
