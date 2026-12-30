import ApplicationServices
import Foundation

/// Serialize presses off the main thread. A slow app must not block hot key delivery.
actor WindowCycler {
    nonisolated let pid: pid_t
    private var cycle = WindowCycle<AXUIElement>(same: { CFEqual($0, $1) })

    init(pid: pid_t) {
        self.pid = pid
    }

    func advance() -> WindowCycleResult {
        guard !Task.isCancelled else { return .inactive }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        do {
            guard let windows = try read(app, kAXWindowsAttribute) as? [AXUIElement] else {
                return .unavailable
            }
            var missingSubrole = false
            let candidates = try windows.filter { window in
                AXUIElementSetMessagingTimeout(window, 0.25)
                guard let subrole = try read(window, kAXSubroleAttribute) as? String else {
                    missingSubrole = true
                    return false
                }
                guard subrole == kAXStandardWindowSubrole else { return false }
                return try read(window, kAXMinimizedAttribute) as? Bool != true
            }
            var focused: CFTypeRef?
            if candidates.count > 1 {
                if let reported = try read(app, kAXFocusedWindowAttribute),
                   candidates.contains(where: { CFEqual($0, reported) }) {
                    focused = reported
                } else {
                    focused = try read(app, kAXMainWindowAttribute)
                }
            }
            let action = cycle.action(windows: candidates) { window in
                guard let focused else { return false }
                return CFEqual(window, focused)
            }
            switch action {
            case .hide:
                // An unclassified window might be the next window in the cycle.
                return missingSubrole ? .interruptedRead : .hide
            case .unavailable: return .interruptedRead
            case .raise(let window):
                // The user may have switched apps while the window list was loading.
                guard try read(app, kAXFrontmostAttribute) as? Bool == true, !Task.isCancelled else {
                    return .inactive
                }
                let raised = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
                guard !Task.isCancelled else { return .inactive }
                let main = AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
                if raised == .success || main == .success { return .raised }
                if raised == .apiDisabled || main == .apiDisabled { return .accessDenied }
                return .unavailable
            }
        } catch ReadError.accessDenied {
            return .deniedRead
        } catch ReadError.interrupted {
            return .interruptedRead
        } catch {
            // A timeout or a window closing during enumeration is not a single-window app.
            return .unavailable
        }
    }

    private enum ReadError: Error { case failed, accessDenied, interrupted }

    private func read(_ element: AXUIElement, _ attribute: String) throws -> CFTypeRef? {
        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(element, attribute as CFString, &value) {
        case .success: return value
        case .attributeUnsupported, .noValue: return nil
        case .apiDisabled: throw ReadError.accessDenied
        case .cannotComplete, .invalidUIElement: throw ReadError.interrupted
        default: throw ReadError.failed
        }
    }
}
