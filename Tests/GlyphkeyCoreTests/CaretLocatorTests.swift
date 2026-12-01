import CoreGraphics
import GlyphkeyCore
import Testing

/// Character bounds as NSTextView reports them for "one\ntwo" in 24 pt text, with
/// 28 pt lines and the first line at y 272 (Cocoa coordinates, y grows upward).
private let text = Array("one\ntwo")
private let bounds: [CGRect] = [
    CGRect(x: 105, y: 272, width: 13, height: 28),
    CGRect(x: 118, y: 272, width: 13, height: 28),
    CGRect(x: 131, y: 272, width: 12.6, height: 28),
    CGRect(x: 143.6, y: 272, width: 251, height: 28), // the newline runs to the line's end
    CGRect(x: 105, y: 244, width: 7.6, height: 28),
    CGRect(x: 112.6, y: 244, width: 17.4, height: 28),
    CGRect(x: 130, y: 244, width: 13, height: 28),
]

private func caret(at location: Int) -> CGRect? {
    CaretLocator.caretLine(
        at: location,
        characterBounds: { bounds.indices.contains($0) ? bounds[$0] : nil },
        character: { text.indices.contains($0) ? String(text[$0]) : nil }
    )
}

@Suite struct CaretLocatorTests {
    @Test func caretBeforeACharacterIsAtItsLeftEdge() {
        #expect(caret(at: 5) == CGRect(x: 112.6, y: 244, width: 0, height: 28))
    }

    @Test func caretAtTheEndOfALineIsOnThatLine() {
        #expect(caret(at: 3) == CGRect(x: 143.6, y: 272, width: 0, height: 28))
    }

    @Test func caretAtTheEndOfTheTextIsAfterTheLastCharacter() {
        #expect(caret(at: 7) == CGRect(x: 143, y: 244, width: 0, height: 28))
    }

    @Test func caretOnAnEmptyLastLineIsUnknown() {
        let lines = Array("one\n")
        let located = CaretLocator.caretLine(
            at: 4,
            characterBounds: { $0 < 4 ? bounds[$0] : nil },
            character: { lines.indices.contains($0) ? String(lines[$0]) : nil }
        )
        #expect(located == nil)
    }

    @Test func boundsWithoutHeightAreIgnored() {
        let located = CaretLocator.caretLine(at: 1, characterBounds: { _ in CGRect(x: 1, y: 1, width: 0, height: 0) }, character: { _ in "a" })
        #expect(located == nil)
    }
}
