import AppKit
import XCTest
@testable import QuickSwitch

final class SwitchFeedbackTests: XCTestCase {
    func testPreviewDefaultsOnAndRemembersOptOut() async throws {
        try await MainActor.run {
            _ = NSApplication.shared
            let suite = "QuickSwitchTests.\(UUID().uuidString)"
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let preview = SwitchPreview(defaults: defaults)
            XCTAssertTrue(preview.isEnabled)
            preview.isEnabled = false
            let reopened = SwitchPreview(defaults: defaults)
            XCTAssertFalse(reopened.isEnabled)
            reopened.show(for: AppBinding.finder.url)
            XCTAssertFalse(reopened.panel.isVisible)
            reopened.isEnabled = true
            XCTAssertTrue(SwitchPreview(defaults: defaults).isEnabled)
        }
    }

    func testShortcutMenuRefreshesAndDisablesActionsWhilePaused() async {
        await MainActor.run {
            let app = NSApplication.shared
            let menu = NSMenu(title: "Shortcuts")
            let action = #selector(NSApplication.hide(_:))
            let finder = AppBinding.finder
            let plan = ShortcutPlan(dock: [], modifiers: [], manual: [finder])
            ShortcutMenu.populate(menu, plan: plan, failed: Set(plan.targets.keys), paused: false,
                                  target: app, action: action)
            let active = menu.items.filter { $0.representedObject is ShortcutPlan.Target }
            XCTAssertEqual(active.count, 1)
            XCTAssertEqual((active.first?.representedObject as? ShortcutPlan.Target)?.url, finder.url)
            XCTAssertEqual(active.first?.keyEquivalent, "")
            XCTAssertEqual(active.first?.isEnabled, true)
            XCTAssertEqual(active.first?.title.contains("shortcut unavailable"), true)

            ShortcutMenu.populate(menu, plan: plan, failed: [], paused: true, target: app, action: action)
            let paused = menu.items.filter { $0.representedObject is ShortcutPlan.Target }
            XCTAssertEqual(paused.count, 1)
            XCTAssertEqual(paused.first?.isEnabled, false)
            XCTAssertEqual(paused.first?.title.contains("shortcut unavailable"), false)

            let empty = ShortcutPlan(dock: [], modifiers: [], manual: [])
            ShortcutMenu.populate(menu, plan: empty, failed: [], paused: false, target: app, action: action)
            XCTAssertEqual(menu.numberOfItems, 1)
            XCTAssertEqual(menu.items.first?.isEnabled, false)
            XCTAssertNil(menu.items.first?.representedObject)
        }
    }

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
