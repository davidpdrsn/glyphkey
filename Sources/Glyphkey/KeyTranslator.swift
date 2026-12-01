import AppKit
import Carbon
import GlyphkeyCore

/// Names keys by what the current keyboard layout types on them without modifiers, so
/// ⇧⌘/ stays ⇧⌘/ and a German layout writes ⌘Z on the key it labels Z.
@MainActor final class KeyTranslator {
    private var layout: Data?

    init() {
        reloadLayout()
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reloadLayout() }
        }
    }

    func key(for keyCode: UInt16) -> Key {
        if let key = Key(layoutIndependentKeyCode: keyCode) { return key }
        if let character = character(for: keyCode) { return .character(character) }
        return .character("#\(keyCode)")
    }

    private func reloadLayout() {
        let source = TISCopyCurrentKeyboardLayoutInputSource().takeRetainedValue()
        guard let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            layout = nil
            return
        }
        layout = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
    }

    private func character(for keyCode: UInt16) -> String? {
        guard let layout else { return nil }
        return layout.withUnsafeBytes { raw -> String? in
            guard let base = raw.baseAddress else { return nil }
            var deadKeyState: UInt32 = 0
            var characters = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = UCKeyTranslate(
                base.assumingMemoryBound(to: UCKeyboardLayout.self),
                keyCode, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState,
                characters.count, &length, &characters
            )
            guard status == noErr, length > 0 else { return nil }
            let text = String(utf16CodeUnits: characters, count: length)
            return text.unicodeScalars.allSatisfy({ $0.properties.generalCategory != .control }) ? text : nil
        }
    }
}
