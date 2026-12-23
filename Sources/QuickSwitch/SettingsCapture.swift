import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Documentation captures use only the app's own views and sample shortcuts.
@MainActor
enum SettingsCapture {
    // A headless runner may never answer a synchronous IconServices request.
    // Only the documentation previews use these local sample icons.
    static func sampleIcon(for url: URL) -> NSImage {
        if let bundle = Bundle(url: url) {
            let file = bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String ?? "AppIcon"
            let name = (file as NSString).deletingPathExtension
            if let resource = bundle.url(forResource: name, withExtension: "icns"),
               let image = NSImage(contentsOf: resource) { return image }
        }
        let app = url.deletingPathExtension().lastPathComponent
        let symbols = ["Finder": "folder.fill", "Mail": "envelope.fill",
                       "Notes": "note.text", "Terminal": "terminal.fill"]
        return NSImage(systemSymbolName: symbols[app] ?? "app", accessibilityDescription: app)
            ?? NSImage(size: NSSize(width: 30, height: 30))
    }

    static var examples: [AppBinding] {
        [
            .finder,
            AppBinding(url: URL(fileURLWithPath: "/System/Applications/Mail.app"),
                       shortcut: Shortcut(code: kVK_ANSI_M, modifiers: .option, label: "M")),
            AppBinding(url: URL(fileURLWithPath: "/System/Applications/Notes.app"),
                       shortcut: Shortcut(code: kVK_ANSI_N, modifiers: [.control, .option], label: "N")),
            AppBinding(url: URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"),
                       shortcut: Shortcut(code: kVK_ANSI_T, modifiers: .option, label: "T"))
        ]
    }

    static func run(controller: AppController, directory: URL) {
        Task { @MainActor in
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                NSApp.activate()
                try await capture(controller, tab: .automatic, appearance: .aqua,
                                  to: directory.appendingPathComponent("QuickSwitch-Automatic.png"))
                try await capture(controller, tab: .manual, appearance: .darkAqua,
                                  to: directory.appendingPathComponent("QuickSwitch-Manual.png"))
                exit(EXIT_SUCCESS)
            } catch {
                fputs("Could not capture QuickSwitch settings: \(error)\n", stderr)
                exit(2)
            }
        }
    }

    private static func capture(_ controller: AppController, tab: SettingsView.Tab,
                                appearance: NSAppearance.Name, to file: URL) async throws {
        fputs("Rendering \(file.lastPathComponent) with sample shortcuts\n", stderr)
        let view = NSHostingView(rootView: SettingsView(controller: controller, initialTab: tab,
                                                       iconForApp: sampleIcon(for:))
            .background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize),
                              styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = view
        window.title = "QuickSwitch"
        window.center()
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }

        // Give the native controls and the List time to finish their first layout.
        try await Task.sleep(for: .milliseconds(500))
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds),
              bitmap.pixelsWide >= 400, bitmap.pixelsHigh >= 200 else { throw CaptureError.invalidSize }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard hasContent(bitmap), let png = bitmap.representation(using: .png, properties: [:]) else {
            throw CaptureError.emptyView
        }
        try png.write(to: file, options: .atomic)
    }

    // Reject a uniform background even if the toolbar or footer rendered.
    private static func hasContent(_ bitmap: NSBitmapImageRep) -> Bool {
        var darkest: CGFloat = 1
        var brightest: CGFloat = 0
        for y in stride(from: bitmap.pixelsHigh / 4, to: bitmap.pixelsHigh * 3 / 4, by: 4) {
            for x in stride(from: 0, to: bitmap.pixelsWide, by: 4) {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                      color.alphaComponent > 0.5 else { continue }
                darkest = min(darkest, color.brightnessComponent)
                brightest = max(brightest, color.brightnessComponent)
                if brightest - darkest > 0.3 { return true }
            }
        }
        return false
    }

    private enum CaptureError: Error { case invalidSize, emptyView }
}
