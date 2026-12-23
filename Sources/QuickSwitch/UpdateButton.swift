import SwiftUI

/// Share Sparkle's live state without retaining the app controller in the About window.
@MainActor
final class UpdateAction: ObservableObject {
    let isConfigured: Bool
    @Published var canCheck = true
    @Published var isReady = false
    private let check: () -> Void

    init(isConfigured: Bool, check: @escaping () -> Void) {
        self.isConfigured = isConfigured
        self.check = check
    }

    var title: String { isReady ? "Install Update…" : "Check for Updates…" }

    func perform() {
        guard isConfigured, canCheck else { return }
        check()
    }
}

@MainActor
struct UpdateButton: View {
    @ObservedObject var action: UpdateAction

    var body: some View {
        Button(action.title) { action.perform() }
            .disabled(!action.canCheck)
    }
}
