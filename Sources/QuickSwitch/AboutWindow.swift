import AppKit
import SwiftUI

enum AboutInfo {
    static let name = "QuickSwitch"
    // Fetching the process icon through IconServices can block the main thread.
    @MainActor static let icon: NSImage = {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let image = NSImage(contentsOf: url) { return image }
        return NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: name)
            ?? NSImage(size: NSSize(width: 88, height: 88))
    }()

    static let website = URL(string: "https://projects.devlin.ph/apps/quickswitch")!
    static let repository = URL(string: "https://github.com/iamdevlinph/macos-app-switch")!
    static let author = URL(string: "https://github.com/iamdevlinph")!

    static func versionLabel(_ info: [String: Any]? = Bundle.main.infoDictionary) -> String {
        guard let version = info?["CFBundleShortVersionString"] as? String,
              !version.isEmpty else { return "Development build" }
        return "Version \(version)"
    }
}

@MainActor
struct AboutView: View {
    let updates: UpdateAction

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 5) {
                Image(nsImage: AboutInfo.icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 88, height: 88)
                    .accessibilityHidden(true)
                Text(AboutInfo.name).font(.title.bold())
                Text(AboutInfo.versionLabel()).foregroundStyle(.secondary)
                if updates.isConfigured {
                    UpdateButton(action: updates)
                        .padding(.top, 5)
                }
            }
            Link("@iamdevlinph", destination: AboutInfo.author)
                .help("View @iamdevlinph on GitHub")
            Divider()
            HStack(spacing: 24) {
                externalLink("Project Website", to: AboutInfo.website)
                externalLink("GitHub Repository", to: AboutInfo.repository)
            }
        }
        .padding(24)
        .frame(width: 360)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func externalLink(_ title: String, to url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 4) {
                Text(title)
                Image(systemName: "arrow.up.right").accessibilityHidden(true)
            }
        }
        .help(url.absoluteString)
    }
}

@MainActor
final class AboutWindow: NSWindow {
    static func make(updates: UpdateAction) -> AboutWindow {
        let view = NSHostingView(rootView: AboutView(updates: updates))
        let window = AboutWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize),
                                 styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.contentView = view
        window.title = "About \(AboutInfo.name)"
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.collectionBehavior = [.moveToActiveSpace]
        window.center()
        return window
    }

    func show() {
        NSApp.unhide(nil)
        makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    // The menu bar utility has no File menu to handle Command-W.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers == "w" {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func cancelOperation(_ sender: Any?) { performClose(sender) }
}
