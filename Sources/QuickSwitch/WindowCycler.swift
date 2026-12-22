import ApplicationServices
import Foundation

/// Serialize presses off the main thread. A slow app must not block hot key delivery.
actor WindowCycler {
    enum Result { case raised, hide, unavailable, inactive }

    nonisolated let pid: pid_t
    private var cycle = WindowCycle<AXUIElement>(same: { CFEqual($0, $1) })

    init(pid: pid_t) {
        self.pid = pid
    }

    func advance() -> Result {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        do {
            guard let windows = try read(app, kAXWindowsAttribute) as? [AXUIElement] else {
                return .unavailable
            }
            let candidates = try windows.filter { window in
                AXUIElementSetMessagingTimeout(window, 0.25)
                guard try read(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole else {
                    return false
                }
                return try read(window, kAXMinimizedAttribute) as? Bool != true
            }
            let focused = candidates.count > 1
                ? try read(app, kAXFocusedWindowAttribute) ?? read(app, kAXMainWindowAttribute)
                : nil
            let action = cycle.action(windows: candidates) { window in
                guard let focused else { return false }
                return CFEqual(window, focused)
            }
            switch action {
            case .hide: return .hide
            case .unavailable: return .unavailable
            case .raise(let window):
                // The user may have switched apps while the window list was loading.
                guard try read(app, kAXFrontmostAttribute) as? Bool == true else { return .inactive }
                let raised = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
                let main = AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
                return raised == .success || main == .success ? .raised : .unavailable
            }
        } catch {
            // A timeout or a window closing during enumeration is not a single-window app.
            return .unavailable
        }
    }

    private enum ReadError: Error { case failed }

    private func read(_ element: AXUIElement, _ attribute: String) throws -> CFTypeRef? {
        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(element, attribute as CFString, &value) {
        case .success: return value
        case .attributeUnsupported, .noValue: return nil
        default: throw ReadError.failed
        }
    }
}
