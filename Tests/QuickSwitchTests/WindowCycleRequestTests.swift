import XCTest
@testable import QuickSwitch

final class WindowCycleRequestTests: XCTestCase {
    func testPermissionLossAndRestoration() {
        XCTAssertEqual(WindowAccess.missing.refreshed(trusted: false), .missing)
        let granted = WindowAccess.missing.refreshed(trusted: true)
        XCTAssertTrue(granted.isTrusted)
        XCTAssertFalse(granted.needsHelp)
        let revoked = granted.refreshed(trusted: false)
        XCTAssertEqual(revoked, .lost)
        XCTAssertFalse(revoked.isTrusted)
        XCTAssertTrue(revoked.needsHelp)
        XCTAssertEqual(revoked.refreshed(trusted: true), .granted)
    }

    func testTrustPollDoesNotConcealAnActualDenialOrPreventAnotherAttempt() {
        let blocked = WindowAccess.blocked.refreshed(trusted: true)
        XCTAssertTrue(blocked.needsHelp)
        XCTAssertTrue(blocked.isTrusted)
        XCTAssertEqual(blocked.refreshed(trusted: false), .lost)
    }

    @MainActor
    func testBriefLossAfterWakeRecoversBeforeCycling() async {
        var trusted = false
        var attempts = 0
        let result = await WindowCycleResult.perform(access: .lost, advance: {
            XCTAssertTrue(trusted)
            attempts += 1
            return .raised
        }, isCurrent: { true }, isTrusted: { trusted }, wait: { trusted = true })
        XCTAssertEqual(result, .raised)
        XCTAssertEqual(attempts, 1)
    }

    @MainActor
    func testMissingOrLostAccessDoesNotReadWindowsOrHideTheApp() async {
        for access in [WindowAccess.lost, .missing, .denied] {
            var waits = 0
            let result = await WindowCycleResult.perform(access: access, advance: {
                XCTFail("Accessibility should not be queried without permission")
                return .unavailable
            }, isCurrent: { true }, isTrusted: { false }, wait: { waits += 1 })
            XCTAssertEqual(result, .accessDenied)
            XCTAssertEqual(waits, access == .lost ? 1 : 0)
        }
    }

    @MainActor
    func testPermissionLostDuringWindowReadPreventsHide() async {
        let result = await WindowCycleResult.perform(access: .granted, advance: {
            .hide
        }, isCurrent: { true }, isTrusted: { false }, wait: { XCTFail("Unexpected retry") })
        XCTAssertEqual(result, .accessDenied)
    }

    @MainActor
    func testTransientReadFailuresRetryOnceWhenStillTrusted() async {
        for failure in [WindowCycleResult.interruptedRead, .deniedRead] {
            var attempts = 0
            var waits = 0
            let result = await WindowCycleResult.perform(access: .granted, advance: {
                attempts += 1
                return attempts == 1 ? failure : .raised
            }, isCurrent: { true }, isTrusted: { true }, wait: { waits += 1 })
            XCTAssertEqual(result, .raised)
            XCTAssertEqual(attempts, 2)
            XCTAssertEqual(waits, 1)
        }
    }

    @MainActor
    func testPersistentFailureDoesNotLoopOrHideTheApp() async {
        for failure in [WindowCycleResult.interruptedRead, .deniedRead] {
            var attempts = 0
            let result = await WindowCycleResult.perform(access: .granted, advance: {
                attempts += 1
                return failure
            }, isCurrent: { true }, isTrusted: { true }, wait: {})
            XCTAssertEqual(result, failure)
            XCTAssertEqual(attempts, 2)
        }
    }

    @MainActor
    func testNoReplayAfterAnActionOrWhenInactive() async {
        for outcome in [WindowCycleResult.raised, .hide, .unavailable, .accessDenied, .inactive] {
            var attempts = 0
            let result = await WindowCycleResult.perform(access: .granted, advance: {
                attempts += 1
                return outcome
            }, isCurrent: { true }, isTrusted: { true }, wait: { XCTFail("Unexpected retry") })
            XCTAssertEqual(result, outcome)
            XCTAssertEqual(attempts, 1)
        }
    }

    @MainActor
    func testNewShortcutOrFrontAppCancelsDelayedRetry() async {
        var current = true
        var attempts = 0
        let result = await WindowCycleResult.perform(access: .granted, advance: {
            attempts += 1
            return .interruptedRead
        }, isCurrent: { current }, isTrusted: { true }, wait: { current = false })
        XCTAssertEqual(result, .inactive)
        XCTAssertEqual(attempts, 1)
    }

    @MainActor
    func testRevocationBeforeOrDuringDelayPreventsRetry() async {
        for initialTrust in [false, true] {
            var trusted = initialTrust
            var attempts = 0
            let result = await WindowCycleResult.perform(access: .granted, advance: {
                attempts += 1
                return .deniedRead
            }, isCurrent: { true }, isTrusted: { trusted }, wait: { trusted = false })
            XCTAssertEqual(result, .accessDenied)
            XCTAssertEqual(attempts, 1)
        }
    }

    @MainActor
    func testSleepOrDisablingCyclingCancelsPendingRetry() async {
        var attempts = 0
        let request = Task { @MainActor in
            await WindowCycleResult.perform(access: .granted, advance: {
                attempts += 1
                return .interruptedRead
            }, isCurrent: { true }, isTrusted: { true }, wait: {
                withUnsafeCurrentTask { $0?.cancel() }
            })
        }
        let result = await request.value
        XCTAssertEqual(result, .inactive)
        XCTAssertEqual(attempts, 1)
    }
}
