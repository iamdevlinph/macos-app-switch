import Carbon

// Install a single application event handler. Only explicitly registered chords
// generate these events. A shortcut recorder uses a separate local monitor.
@MainActor
final class HotKeys {
    private static let signature: OSType = 0x51535754 // QSWT
    private var handler: EventHandlerRef?
    private var serial: UInt32 = 0
    private var registrations: [KeyChord: (id: UInt32, ref: EventHotKeyRef)] = [:]
    private var keys: [UInt32: KeyChord] = [:]
    private var down = Set<UInt32>()
    var onPress: ((KeyChord) -> Void)?

    private func installHandler() -> Bool {
        if handler != nil { return true }
        var events = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        ]
        let context = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(GetEventDispatcherTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID(signature: 0, id: 0)
            let code = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                         EventParamType(typeEventHotKeyID), nil,
                                         MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard code == noErr else { return code }
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            // The dispatcher delivers these events on the main event loop.
            return MainActor.assumeIsolated {
                let owner = Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue()
                return owner.receive(key, pressed: pressed)
            }
        }, 2, &events, context, &handler)
        return status == noErr
    }

    private func receive(_ key: EventHotKeyID, pressed: Bool) -> OSStatus {
        guard key.signature == Self.signature, let chord = keys[key.id] else {
            return OSStatus(eventNotHandledErr)
        }
        if !pressed {
            down.remove(key.id)
        } else if down.insert(key.id).inserted {
            onPress?(chord)
        }
        return noErr
    }

    // Preserve successful registrations when only destinations change. Missing
    // registrations can be retried without creating a gap for working keys.
    @discardableResult
    func sync(_ desired: Set<KeyChord>, reset: Bool = false) -> Set<KeyChord> {
        for key in Array(registrations.keys) where reset || !desired.contains(key) {
            guard let entry = registrations.removeValue(forKey: key) else { continue }
            UnregisterEventHotKey(entry.ref)
            keys[entry.id] = nil
            down.remove(entry.id)
        }
        guard !desired.isEmpty, installHandler() else { return desired }
        var failed = Set<KeyChord>()
        for key in desired where registrations[key] == nil {
            serial &+= 1
            let identity = EventHotKeyID(signature: Self.signature, id: serial)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(key.code, key.modifiers.rawValue, identity,
                                             GetEventDispatcherTarget(), 0, &ref)
            if status == noErr, let ref {
                registrations[key] = (serial, ref)
                keys[serial] = key
            } else {
                failed.insert(key)
            }
        }
        return failed
    }

    func shutdown() {
        sync([])
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }
}
