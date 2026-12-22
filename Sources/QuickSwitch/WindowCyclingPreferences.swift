import Foundation

struct WindowCyclingPreferences {
    static let defaultEnabled = true
    let defaults: UserDefaults

    private let enabledKey = "cycleWindows"
    private let promptKey = "didOfferWindowAccessibility"

    var enabled: Bool {
        get { defaults.object(forKey: enabledKey) as? Bool ?? Self.defaultEnabled }
        nonmutating set { defaults.set(newValue, forKey: enabledKey) }
    }

    /// Only offer access on the first settings visit. A saved value means the
    /// user already made a choice in the toggle, including in v0.4.0.
    func takeInitialPrompt(hasAccess: Bool) -> Bool {
        guard defaults.object(forKey: enabledKey) == nil,
              !defaults.bool(forKey: promptKey) else { return false }
        defaults.set(true, forKey: promptKey)
        return enabled && !hasAccess
    }
}
