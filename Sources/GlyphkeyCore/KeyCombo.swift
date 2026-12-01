/// A modifier key. The cases are in the order macOS menus write them.
public enum Modifier: String, CaseIterable, Codable, Sendable {
    case fn, control, option, shift, command

    public var glyph: String {
        switch self {
        case .fn: "Fn"
        case .control: "⌃"
        case .option: "⌥"
        case .shift: "⇧"
        case .command: "⌘"
        }
    }

    /// Writes modifiers in macOS menu order, whatever order they were pressed in.
    public static func text(_ modifiers: Set<Modifier>) -> String {
        allCases.filter(modifiers.contains).map(\.glyph).joined()
    }
}

/// A key that isn't a modifier.
public enum Key: Hashable, Codable, Sendable {
    /// A key that types a character, as the current layout types it without modifiers.
    case character(String)
    case named(NamedKey)
    case function(Int)

    public var label: String {
        switch self {
        case .character(let character): character.uppercased()
        case .named(let key): key.label
        case .function(let number): "F\(number)"
        }
    }

    /// The key for a virtual key code whose label doesn't depend on the keyboard layout.
    public init?(layoutIndependentKeyCode keyCode: UInt16) {
        if let key = NamedKey(keyCode: keyCode) {
            self = .named(key)
        } else if let number = Self.functionKeyNumbers[keyCode] {
            self = .function(number)
        } else {
            return nil
        }
    }

    private static let functionKeyNumbers: [UInt16: Int] = [
        122: 1, 120: 2, 99: 3, 118: 4, 96: 5, 97: 6, 98: 7, 100: 8, 101: 9, 109: 10,
        103: 11, 111: 12, 105: 13, 107: 14, 113: 15, 106: 16, 64: 17, 79: 18, 80: 19, 90: 20,
    ]
}

/// Keys with a fixed label. Common keys get the symbol from macOS menus. The rest get
/// a word, since few people know the symbols for Escape or Page Up.
public enum NamedKey: String, CaseIterable, Codable, Sendable {
    case returnKey, tab, delete, forwardDelete
    case leftArrow, rightArrow, upArrow, downArrow
    case escape, space, pageUp, pageDown, home, end, keypadEnter, keypadClear, help

    public var label: String {
        switch self {
        case .returnKey: "↩"
        case .tab: "⇥"
        case .delete: "⌫"
        case .forwardDelete: "⌦"
        case .leftArrow: "←"
        case .rightArrow: "→"
        case .upArrow: "↑"
        case .downArrow: "↓"
        case .escape: "Esc"
        case .space: "Space"
        case .pageUp: "PgUp"
        case .pageDown: "PgDn"
        case .home: "Home"
        case .end: "End"
        case .keypadEnter: "Enter"
        case .keypadClear: "Clear"
        case .help: "Help"
        }
    }

    public var keyCode: UInt16 {
        switch self {
        case .returnKey: 36
        case .tab: 48
        case .space: 49
        case .delete: 51
        case .escape: 53
        case .keypadClear: 71
        case .keypadEnter: 76
        case .help: 114
        case .home: 115
        case .pageUp: 116
        case .forwardDelete: 117
        case .end: 119
        case .pageDown: 121
        case .leftArrow: 123
        case .rightArrow: 124
        case .downArrow: 125
        case .upArrow: 126
        }
    }

    public init?(keyCode: UInt16) {
        guard let key = Self.allCases.first(where: { $0.keyCode == keyCode }) else { return nil }
        self = key
    }
}

public struct KeyCombo: Hashable, Codable, Sendable {
    public var modifiers: Set<Modifier>
    public var key: Key

    public init(_ modifiers: Set<Modifier>, _ key: Key) {
        self.modifiers = modifiers
        self.key = key
    }

    public var text: String { Modifier.text(modifiers) + key.label }
}
