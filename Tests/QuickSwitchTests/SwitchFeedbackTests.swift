import AppKit
import XCTest
@testable import QuickSwitch

final class SwitchFeedbackTests: XCTestCase {
    func testSampleShortcutsHaveRenderableIcons() async {
        await MainActor.run {
            _ = NSApplication.shared
            for binding in SettingsCapture.examples {
                let image = SettingsCapture.sampleIcon(for: binding.url)
                XCTAssertNotNil(image.tiffRepresentation, binding.url.lastPathComponent)
            }
        }
    }

    func testMenuIconRendersAsAnAccessibleTemplate() async {
        await MainActor.run {
            _ = NSApplication.shared
            let image = MenuBarIcon.normal
            XCTAssertTrue(image.isTemplate)
            XCTAssertEqual(image.accessibilityDescription, "QuickSwitch")
            XCTAssertEqual(image.size, NSSize(width: 19, height: 18))
            XCTAssertNotNil(image.tiffRepresentation)
        }
    }

    func testPanelDoesNotTakeFocusOrInterceptClicks() async {
        await MainActor.run {
            _ = NSApplication.shared
            let preview = SwitchPreview()
            let panel = preview.panel
            XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
            XCTAssertFalse(panel.canBecomeKey)
            XCTAssertFalse(panel.canBecomeMain)
            XCTAssertTrue(panel.ignoresMouseEvents)
            XCTAssertFalse(panel.hidesOnDeactivate)
            XCTAssertTrue(panel.collectionBehavior.contains(.ignoresCycle))
            XCTAssertTrue(panel.collectionBehavior.contains(.fullScreenAuxiliary))
            XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllSpaces))
            XCTAssertFalse(panel.isVisible)
        }
    }

    func testPreviewCentersOnOffsetDisplay() async {
        await MainActor.run {
            let screen = NSRect(x: -1920, y: 160, width: 1920, height: 1080)
            let size = NSSize(width: 132, height: 132)
            let origin = SwitchPreview.centeredOrigin(size: size, screen: screen)
            XCTAssertEqual(origin, NSPoint(x: -1026, y: 634))
        }
    }
}
