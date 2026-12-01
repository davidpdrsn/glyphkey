import CoreGraphics
import GlyphkeyCore

/// Applies an edit by typing into the focused app, which works in any text field,
/// including web views and terminals.
@MainActor enum TextTyper {
    /// Marks the events Glyphkey posts, so its own tap lets them through.
    static let marker: Int64 = 0x474C_5950

    static func apply(_ edit: TextEdit) {
        let source = CGEventSource(stateID: .privateState)
        for _ in 0..<edit.deleteCount {
            post(source, keyCode: NamedKey.delete.keyCode, text: nil)
        }
        for character in edit.insert {
            post(source, keyCode: 0, text: String(character))
        }
    }

    private static func post(_ source: CGEventSource?, keyCode: UInt16, text: String?) {
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: keyDown) else { continue }
            // The user is still holding the combo's modifiers. Without clearing them, the
            // app would get ⌘⌫ instead of ⌫.
            event.flags = []
            if let text {
                let units = Array(text.utf16)
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            }
            event.setIntegerValueField(.eventSourceUserData, value: marker)
            event.post(tap: .cgSessionEventTap)
        }
    }
}
