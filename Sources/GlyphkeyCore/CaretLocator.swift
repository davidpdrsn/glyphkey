import CoreGraphics

/// Finds the caret from the bounds a text view reports for character ranges.
///
/// It never asks for the bounds of the empty range at the caret. NSTextView reports
/// those one line too high, which put the badge on the line being written. The bounds
/// of single characters are right, newlines included, so it measures the character
/// at the caret or the one before it.
public enum CaretLocator {
    /// The caret as a zero-width rect as tall as its line, in the coordinates
    /// `characterBounds` uses. Nil when neither neighbor has bounds.
    ///
    /// - Parameters:
    ///   - location: The caret's offset, in the text view's units.
    ///   - characterBounds: The bounds of the one-character range at an offset, or nil
    ///     when the view reports none.
    ///   - character: The character at an offset.
    public static func caretLine(
        at location: Int,
        characterBounds: (Int) -> CGRect?,
        character: (Int) -> String?
    ) -> CGRect? {
        if let next = characterBounds(location), next.height > 0 {
            return CGRect(x: next.minX, y: next.minY, width: 0, height: next.height)
        }
        // A newline before the caret is on the line above it.
        if location > 0, character(location - 1) != "\n",
           let previous = characterBounds(location - 1), previous.height > 0 {
            return CGRect(x: previous.maxX, y: previous.minY, width: 0, height: previous.height)
        }
        return nil
    }
}
