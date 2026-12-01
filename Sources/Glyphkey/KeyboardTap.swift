import AppKit
import GlyphkeyCore

/// Sees every key event and mouse click in the login session before any app does, and
/// drops or holds back the ones the handler says to. Needs the Accessibility permission.
@MainActor final class KeyboardTap {
    typealias Handler = @MainActor (InputEvent) -> Disposition

    private let handler: Handler
    private let translator = KeyTranslator()
    private var port: CFMachPort?
    /// Arrow and function keys also set the Fn flag, so Fn counts as held only between
    /// its own flags-changed events.
    private var fnHeld = false

    init(handler: @escaping Handler) {
        self.handler = handler
    }

    /// Returns false when macOS refuses the tap, which it does without the permission.
    func start() -> Bool {
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                let tap = Unmanaged<KeyboardTap>.fromOpaque(refcon!).takeUnretainedValue()
                let disposition = MainActor.assumeIsolated { tap.process(type, event) }
                switch disposition {
                case .pass:
                    return Unmanaged.passUnretained(event)
                case .swallow:
                    return nil
                case .passAfterEffects:
                    // The handler has posted its events. Post this one after them.
                    guard let copy = event.copy() else { return Unmanaged.passUnretained(event) }
                    copy.setIntegerValueField(.eventSourceUserData, value: TextTyper.marker)
                    copy.post(tap: .cgSessionEventTap)
                    return nil
                }
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        self.port = port
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    private func process(_ type: CGEventType, _ event: CGEvent) -> Disposition {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return .pass
        case _ where event.getIntegerValueField(.eventSourceUserData) == TextTyper.marker:
            return .pass
        case .flagsChanged:
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            if keyCode == fnKeyCode { fnHeld = event.flags.contains(.maskSecondaryFn) }
            return handler(.modifiersChanged(modifiers(event.flags)))
        case .keyDown:
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            let press = KeyPress(
                keyCode: keyCode,
                combo: KeyCombo(modifiers(event.flags), translator.key(for: keyCode)),
                isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            )
            return handler(.keyDown(press))
        case .keyUp:
            return handler(.keyUp(keyCode: UInt16(event.getIntegerValueField(.keyboardEventKeycode))))
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            return handler(.mouseDown)
        default:
            return .pass
        }
    }

    private func modifiers(_ flags: CGEventFlags) -> Set<Modifier> {
        var modifiers: Set<Modifier> = []
        if fnHeld { modifiers.insert(.fn) }
        if flags.contains(.maskControl) { modifiers.insert(.control) }
        if flags.contains(.maskAlternate) { modifiers.insert(.option) }
        if flags.contains(.maskShift) { modifiers.insert(.shift) }
        if flags.contains(.maskCommand) { modifiers.insert(.command) }
        return modifiers
    }
}

private let fnKeyCode: UInt16 = 63
