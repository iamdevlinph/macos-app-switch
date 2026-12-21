import XCTest
@testable import QuickSwitch

final class DockReaderTests: XCTestCase {
    private func pin(_ location: String) -> [String: Any] {
        ["tile-type": "file-tile", "tile-data": ["file-data": ["_CFURLString": location]]]
    }

    func testPinsKeepDockOrderAcrossMovesAndIgnoreFinderAndSpacers() {
        let first = pin("file:///Applications/Example%20Editor.app/")
        let second = pin("/System/Applications/Notes.app")
        let pins: [[String: Any]] = [
            pin("file:///System/Library/CoreServices/Finder.app/"),
            first, ["tile-type": "spacer-tile"], ["tile-type": "small-spacer-tile"],
            pin("file:///Users/example/notes.txt"), second
        ]
        XCTAssertEqual(DockReader.parse(pins)?.map(\.lastPathComponent), ["Example Editor.app", "Notes.app"])
        XCTAssertEqual(DockReader.parse([second, first])?.map(\.lastPathComponent), ["Notes.app", "Example Editor.app"])
    }

    func testEmptyPinsAreDifferentFromUnreadablePreferences() {
        XCTAssertEqual(DockReader.parse([[String: Any]]()), [])
        XCTAssertEqual(DockReader.parse([["tile-type": "spacer-tile"]]), [])
        XCTAssertNil(DockReader.parse(nil))
        XCTAssertNil(DockReader.parse("broken"))
        XCTAssertNil(DockReader.parse([["tile-type": "file-tile"]]))
    }

    func testAnUnreadablePinDoesNotShiftLaterShortcuts() {
        let next = pin("/Applications/Next.app")
        for invalid in ["", "relative.app", "https://example.org/Bad.app", "file://remote/App.app"] {
            XCTAssertNil(DockReader.parse([pin(invalid), next]))
        }
        let missing = pin("file:///Volumes/Offline/First.app/")
        XCTAssertEqual(DockReader.parse([missing, next])?.map(\.lastPathComponent), ["First.app", "Next.app"])
    }

    func testResolvesBundleOnlyPinsAndSkipsFinderByIdentifier() {
        let finder: [String: Any] = ["tile-type": "file-tile", "tile-data": ["bundle-identifier": "com.apple.finder"]]
        let app: [String: Any] = ["tile-type": "file-tile", "tile-data": ["bundle-identifier": "example.editor"]]
        let editor = URL(fileURLWithPath: "/Applications/Editor.app", isDirectory: true)
        let result = DockReader.parse([finder, app]) { identifier in
            XCTAssertEqual(identifier, "example.editor")
            return editor
        }
        XCTAssertEqual(result, [editor])
    }
}
