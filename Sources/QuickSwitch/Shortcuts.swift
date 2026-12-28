import AppKit
import Carbon.HIToolbox

struct Modifiers: OptionSet, Hashable, Codable {
    let rawValue: UInt32
    static let control = Self(rawValue: UInt32(controlKey))
    static let option = Self(rawValue: UInt32(optionKey))
    static let shift = Self(rawValue: UInt32(shiftKey))
    static let command = Self(rawValue: UInt32(cmdKey))

    var symbols: String {
        var label = ""
        if contains(.control) { label += "⌃" }
        if contains(.option) { label += "⌥" }
        if contains(.shift) { label += "⇧" }
        if contains(.command) { label += "⌘" }
        return label
    }

    static func from(_ flags: NSEvent.ModifierFlags) -> Self {
        var result: Self = []
        if flags.contains(.control) { result.insert(.control) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.command) { result.insert(.command) }
        return result
    }
}

// Identify shortcuts by the physical key and modifier mask, never the typed character.
struct KeyChord: Hashable, Codable {
    let code: UInt32
    let modifiers: Modifiers
}

struct Shortcut: Codable, Equatable {
    let chord: KeyChord
    let label: String
    var display: String { chord.modifiers.symbols + label }

    init(code: Int, modifiers: Modifiers, label: String) {
        self.chord = KeyChord(code: UInt32(code), modifiers: modifiers)
        self.label = label
    }

    init?(event: NSEvent) {
        let modifiers = Modifiers.from(event.modifierFlags)
        guard !modifiers.isEmpty else { return nil }
        let code = Int(event.keyCode)
        let key = Self.specialKeys[code] ?? event.characters(byApplyingModifiers: [])?.uppercased()
        guard let key, !key.isEmpty, key.rangeOfCharacter(from: .controlCharacters) == nil else {
            return nil
        }
        self.init(code: code, modifiers: modifiers, label: key)
    }

    private static let specialKeys: [Int: String] = [
        kVK_Space: "Space", kVK_Tab: "⇥", kVK_Return: "↩", kVK_Delete: "⌫",
        kVK_ForwardDelete: "⌦", kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞",
        kVK_PageDown: "⇟", kVK_LeftArrow: "←", kVK_RightArrow: "→",
        kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_ANSI_KeypadEnter: "⌤",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
        kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
        kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16",
        kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20"
    ]
}

struct AppBinding: Identifiable, Codable, Equatable {
    let id: UUID
    let url: URL
    let bundleID: String?
    var shortcut: Shortcut?

    init(url: URL, shortcut: Shortcut? = nil) {
        id = UUID()
        self.url = url
        bundleID = Bundle(url: url)?.bundleIdentifier
        self.shortcut = shortcut
    }

    static var finder: AppBinding {
        AppBinding(url: URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app", isDirectory: true),
                   shortcut: Shortcut(code: kVK_ANSI_E, modifiers: .option, label: "E"))
    }
}

struct ShortcutPlan {
    struct Target {
        enum Action { case open, hide, cycle }

        var url: URL
        let bundleID: String?
        let shortcut: Shortcut
        let replacedDockApp: URL?

        func action(frontURL: URL?, frontBundleID: String?, canCycle: Bool) -> Action {
            guard let frontURL,
                  frontURL.resolvingSymlinksInPath().path == url.resolvingSymlinksInPath().path ||
                  (frontBundleID != nil && frontBundleID == (bundleID ?? Bundle(url: url)?.bundleIdentifier))
            else { return .open }
            return canCycle ? .cycle : .hide
        }
    }

    static let digits = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
                         kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9, kVK_ANSI_0]

    private(set) var targets: [KeyChord: Target] = [:]
    private(set) var overrides: [String] = []
    private var dockKeys: [KeyChord] = []
    private var manualKeys: [KeyChord] = []

    // Keep Dock order (1 through 0) and the order of the Manual pane. Resolve
    // both through the same map as the hot keys so an override appears once.
    var dockTargets: [Target] { dockKeys.compactMap { targets[$0] } }
    var manualTargets: [Target] { manualKeys.compactMap { targets[$0] } }

    init(dock: [URL], modifiers: Modifiers, manual: [AppBinding]) {
        if !modifiers.isEmpty {
            for (index, url) in dock.prefix(Self.digits.count).enumerated() {
                let key = Shortcut(code: Self.digits[index], modifiers: modifiers, label: String((index + 1) % 10))
                dockKeys.append(key.chord)
                targets[key.chord] = Target(url: url, bundleID: nil, shortcut: key, replacedDockApp: nil)
            }
        }
        let automatic = targets
        for binding in manual {
            guard let key = binding.shortcut, !key.chord.modifiers.isEmpty else { continue }
            if let displaced = automatic[key.chord] {
                overrides.append(displaced.shortcut.display)
            } else if targets[key.chord] == nil {
                manualKeys.append(key.chord)
            }
            targets[key.chord] = Target(url: binding.url, bundleID: binding.bundleID,
                                        shortcut: key, replacedDockApp: automatic[key.chord]?.url)
        }
    }
}

/// Keep the current assignments available for display while temporarily releasing every key.
struct ShortcutSession {
    var plan = ShortcutPlan(dock: [], modifiers: [], manual: [])
    var paused = false

    var keysToRegister: Set<KeyChord> { paused ? [] : Set(plan.targets.keys) }

    func target(for key: KeyChord) -> ShortcutPlan.Target? {
        paused ? nil : plan.targets[key]
    }
}
