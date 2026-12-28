import AppKit
import QuartzCore

// A single, click-through panel follows the shortcut destination across Spaces.
@MainActor
final class SwitchPreview {
    final class Panel: NSPanel {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    private let icon = NSImageView(frame: NSRect(x: 10, y: 10, width: 112, height: 112))
    private var dismissal: Task<Void, Never>?
    private let defaults: UserDefaults
    private let enabledKey = "showAppPreview"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isEnabled: Bool {
        get { defaults.object(forKey: enabledKey) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: enabledKey)
            if !newValue { dismiss() }
        }
    }

    private(set) lazy var panel: Panel = {
        let frame = NSRect(x: 0, y: 0, width: 132, height: 132)
        let window = Panel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.ignoresMouseEvents = true
        window.isExcludedFromWindowsMenu = true
        window.animationBehavior = .none
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]

        let background = NSVisualEffectView(frame: frame)
        background.blendingMode = .behindWindow
        background.material = .hudWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 30
        background.layer?.cornerCurve = .continuous
        background.layer?.masksToBounds = true
        icon.imageScaling = .scaleProportionallyUpOrDown
        background.addSubview(icon)
        window.contentView = background
        return window
    }()

    static func centeredOrigin(size: NSSize, screen: NSRect) -> NSPoint {
        NSPoint(x: (screen.midX - size.width / 2).rounded(),
                y: (screen.midY - size.height / 2).rounded())
    }

    func show(for appURL: URL) {
        guard isEnabled, let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        dismissal?.cancel()
        icon.image = NSWorkspace.shared.icon(forFile: appURL.path)
        let layer = panel.contentView?.layer
        layer?.removeAnimation(forKey: "dismiss")
        panel.setFrameOrigin(Self.centeredOrigin(size: panel.frame.size, screen: screen.frame))
        panel.orderFrontRegardless()

        // Replace the previous fade and deadline when shortcuts arrive in quick succession.
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [1, 1, 0]
            fade.keyTimes = [0, 0.76, 1]
            fade.duration = 0.6
            fade.fillMode = .forwards
            fade.isRemovedOnCompletion = false
            layer?.add(fade, forKey: "dismiss")
        }
        dismissal = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(600))
            } catch { return }
            guard !Task.isCancelled else { return }
            self?.dismiss()
        }
    }

    func dismiss() {
        guard let dismissal else { return }
        dismissal.cancel()
        self.dismissal = nil
        panel.orderOut(nil)
        panel.contentView?.layer?.removeAnimation(forKey: "dismiss")
        icon.image = nil
    }
}
