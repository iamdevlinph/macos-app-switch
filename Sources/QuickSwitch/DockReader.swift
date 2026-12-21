import AppKit
import CoreFoundation

enum DockReader {
    private static let finderPath = "/System/Library/CoreServices/Finder.app"

    /// A missing snapshot is distinct from a user removing all their pins.
    @MainActor
    static func read() -> [URL]? {
        let domain = "com.apple.dock" as CFString
        // Refresh cached values after an external edit. We never set Dock preferences.
        guard CFPreferencesAppSynchronize(domain) else { return nil }
        let pins = CFPreferencesCopyAppValue("persistent-apps" as CFString, domain)
        return parse(pins) { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
    }

    static func parse(_ value: Any?, locateApp: (String) -> URL? = { _ in nil }) -> [URL]? {
        guard let tiles = value as? [[String: Any]] else { return nil }
        var apps: [URL] = []
        for tile in tiles {
            guard let type = tile["tile-type"] as? String else { return nil }
            if type != "file-tile" { continue } // Spacers don't occupy a shortcut.
            guard let data = tile["tile-data"] as? [String: Any] else { return nil }
            let id = data["bundle-identifier"] as? String
            if id == "com.apple.finder" { continue }

            let file = data["file-data"] as? [String: Any]
            let path = file?["_CFURLString"] as? String
            // Don't drop a missing app and silently shift every following shortcut.
            // A well-formed pin keeps its place even when its volume is offline.
            guard let url = path.flatMap(localURL) ?? id.flatMap(locateApp) else { return nil }
            if url.pathExtension.lowercased() == "app",
               url.path != finderPath, url.path != finderPath + "/" {
                apps.append(url)
            }
        }
        return apps
    }

    private static func localURL(_ string: String) -> URL? {
        if string.hasPrefix("/") { return URL(fileURLWithPath: string, isDirectory: true) }
        guard let url = URL(string: string), url.isFileURL, url.path.hasPrefix("/"),
              (url.host ?? "").isEmpty || url.host == "localhost" else { return nil }
        return url
    }
}
