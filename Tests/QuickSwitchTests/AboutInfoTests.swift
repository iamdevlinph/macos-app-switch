import AppKit
import XCTest
@testable import QuickSwitch

final class AboutInfoTests: XCTestCase {
    func testUsesTheInstalledMarketingVersion() {
        XCTAssertEqual(AboutInfo.versionLabel(["CFBundleShortVersionString": "1.2.3",
                                               "CFBundleVersion": "42"]), "Version 1.2.3")
        XCTAssertEqual(AboutInfo.versionLabel(nil), "Development build")
        XCTAssertEqual(AboutInfo.versionLabel(["CFBundleShortVersionString": ""]), "Development build")
    }

    func testProjectAndAuthorLinks() {
        XCTAssertEqual(AboutInfo.website.absoluteString, "https://projects.devlin.ph/apps/quickswitch")
        XCTAssertEqual(AboutInfo.repository.absoluteString, "https://github.com/iamdevlinph/macos-app-switch")
        XCTAssertEqual(AboutInfo.author.absoluteString, "https://github.com/iamdevlinph")
    }

    func testAboutReservesSpaceForUpdatesOnlyWhenConfigured() async {
        await MainActor.run {
            _ = NSApplication.shared
            var checks = 0
            let development = UpdateAction(isConfigured: false) { checks += 1 }
            let release = UpdateAction(isConfigured: true) { checks += 1 }
            let withoutButton = AboutWindow.make(updates: development)
            let withButton = AboutWindow.make(updates: release)
            defer {
                withoutButton.close()
                withButton.close()
            }
            XCTAssertGreaterThan(withButton.frame.height, withoutButton.frame.height)
            XCTAssertEqual(withButton.frame.width, withoutButton.frame.width)
            development.perform()
            XCTAssertEqual(checks, 0)
        }
    }

    func testUpdateActionFollowsSparkleAvailabilityAndReadiness() async {
        await MainActor.run {
            var checks = 0
            let updates = UpdateAction(isConfigured: true) { checks += 1 }
            XCTAssertEqual(updates.title, "Check for Updates…")
            updates.perform()
            XCTAssertEqual(checks, 1)

            updates.canCheck = false
            updates.perform()
            XCTAssertEqual(checks, 1)

            updates.isReady = true
            updates.canCheck = true
            XCTAssertEqual(updates.title, "Install Update…")
            updates.perform()
            XCTAssertEqual(checks, 2)
            updates.isReady = false
            XCTAssertEqual(updates.title, "Check for Updates…")
        }
    }
}
