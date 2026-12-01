/// Changes text just typed at the caret: press Delete `deleteCount` times, then type `insert`.
public struct TextEdit: Equatable, Sendable {
    public var deleteCount: Int
    public var insert: String

    public init(deleteCount: Int, insert: String) {
        self.deleteCount = deleteCount
        self.insert = insert
    }

    /// The edit that turns `old`, the text just before the caret, into `new`.
    /// Keeps their common prefix, since Delete removes one character from the end.
    /// Returns nil when they are equal.
    public static func from(_ old: String, to new: String) -> TextEdit? {
        guard old != new else { return nil }
        let common = zip(old, new).prefix { $0 == $1 }.count
        return TextEdit(deleteCount: old.count - common, insert: String(new.dropFirst(common)))
    }
}
