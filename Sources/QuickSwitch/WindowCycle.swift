/// Accessibility can report the newly raised window first on every press.
/// Keep the surviving windows in order so three windows cycle A → B → C → A.
struct WindowCycle<Window> {
    enum Action {
        case hide
        case raise(Window)
        case unavailable
    }

    private var order: [Window] = []
    private let same: (Window, Window) -> Bool

    init(same: @escaping (Window, Window) -> Bool) {
        self.same = same
    }

    mutating func action(windows: [Window], isFocused: (Window) -> Bool) -> Action {
        // An empty Accessibility response cannot confirm a single-window app.
        guard !windows.isEmpty else { return .unavailable }
        // Use fresh handles. Closed and minimized windows drop out of the cycle.
        var current = order.compactMap { old in windows.first { same(old, $0) } }
        for window in windows where !current.contains(where: { same(window, $0) }) {
            current.append(window)
        }
        order = current
        guard order.count > 1 else { return .hide }
        guard let index = order.firstIndex(where: isFocused) else { return .unavailable }
        return .raise(order[(index + 1) % order.count])
    }
}

extension WindowCycle.Action: Equatable where Window: Equatable {}
