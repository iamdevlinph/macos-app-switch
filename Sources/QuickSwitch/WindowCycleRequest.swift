/// Trust and the result of an actual Accessibility call can disagree. Keep the
/// warning until a real request works or the user grants access again.
enum WindowAccess {
    case missing   // No permission at startup or cycling is off.
    case granted
    case lost      // Previously granted. Recheck once in case the loss is brief.
    case denied    // A repeat press confirmed that permission is missing.
    case blocked   // macOS reports trust, but an Accessibility operation was denied.

    var isTrusted: Bool { self == .granted || self == .blocked }
    var needsHelp: Bool { self == .lost || self == .denied || self == .blocked }

    func refreshed(trusted: Bool) -> Self {
        guard trusted != isTrusted else { return self }
        return trusted ? .granted : .lost
    }
}

enum WindowCycleResult: Sendable {
    case raised, hide, inactive, unavailable, accessDenied, interruptedRead, deniedRead

    /// Only retry before any window action. A timed-out raise may still have
    /// succeeded, so replaying it could switch past the intended window.
    @MainActor
    static func perform(
        access: WindowAccess,
        advance: () async -> Self,
        isCurrent: () -> Bool,
        isTrusted: () -> Bool,
        wait: () async throws -> Void = { try await Task.sleep(for: .milliseconds(150)) }
    ) async -> Self {
        func checkedAdvance() async -> Self {
            let result = await advance()
            // A permission change during enumeration can leave an incomplete list.
            if result == .hide && !isTrusted() { return .accessDenied }
            return result
        }

        guard !Task.isCancelled else { return .inactive }
        if access.isTrusted {
            let first = await checkedAdvance()
            guard first == .interruptedRead || first == .deniedRead else { return first }
            guard isTrusted() else { return .accessDenied }
        } else if access != .lost {
            return .accessDenied
        }
        guard isCurrent() else { return .inactive }
        do { try await wait() } catch { return .inactive }
        guard !Task.isCancelled, isCurrent() else { return .inactive }
        guard isTrusted() else { return .accessDenied }
        return await checkedAdvance()
    }
}
