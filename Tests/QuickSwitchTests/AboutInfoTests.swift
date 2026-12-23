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
}
