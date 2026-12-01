import AppKit
import GlyphkeyCore
import SwiftUI

/// The `caret` render scenario. Real NSTextViews in three caret positions, each shown
/// twice: with the badge placed from the empty-range bounds, as the first build did, and
/// with CaretLocator. Text views answer accessibility requests through
/// `accessibilityFrame(for:)`, so these are the rects an Accessibility client gets. The
/// red bar is the caret from the layout manager, which doesn't go through accessibility.
@MainActor enum CaretProof {
    private struct Case {
        var name: String
        var text: String
        var caret: Int
    }

    private static let cases = [
        Case(name: "End of text", text: "Ideas\nTODO ", caret: 11),
        Case(name: "Middle of a line", text: "Ideas\nTODO later", caret: 11),
        Case(name: "End of a line", text: "Ideas\nTODO\nlater", caret: 10),
    ]

    private static let cell = NSSize(width: 300, height: 170)
    private static let header: CGFloat = 28

    /// Builds the grid in `window`. Text views report screen coordinates, so the badges
    /// are placed after the window is ordered in.
    static func build(in window: NSWindow) -> NSView {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: cell.width * 2, height: header + cell.height * CGFloat(cases.count)))
        window.setContentSize(root.frame.size)
        window.contentView = root
        for (column, title) in ["Before: empty-range bounds", "After: CaretLocator"].enumerated() {
            let label = NSTextField(labelWithString: title)
            label.font = .boldSystemFont(ofSize: 13)
            label.frame = NSRect(x: CGFloat(column) * cell.width + 12, y: root.frame.height - header + 4, width: cell.width - 24, height: 18)
            root.addSubview(label)
        }
        var textViews: [(NSTextView, Case, Int)] = []
        for (row, item) in cases.enumerated() {
            for column in 0..<2 {
                let origin = NSPoint(x: CGFloat(column) * cell.width, y: root.frame.height - header - CGFloat(row + 1) * cell.height)
                let label = NSTextField(labelWithString: item.name)
                label.textColor = .secondaryLabelColor
                label.frame = NSRect(x: origin.x + 12, y: origin.y + cell.height - 22, width: cell.width - 24, height: 16)
                root.addSubview(label)
                let textView = NSTextView(frame: NSRect(x: origin.x + 12, y: origin.y + 10, width: cell.width - 24, height: cell.height - 36))
                textView.font = .systemFont(ofSize: 24)
                textView.string = item.text
                textView.setSelectedRange(NSRange(location: item.caret, length: 0))
                root.addSubview(textView)
                textViews.append((textView, item, column))
            }
        }
        window.orderFrontRegardless()
        root.layoutSubtreeIfNeeded()
        for (textView, item, column) in textViews {
            drawCaret(in: textView, at: item.caret)
            let line = column == 0
                ? textView.accessibilityFrame(for: NSRange(location: item.caret, length: 0))
                : located(in: textView, at: item.caret)
            guard let line else { continue }
            let origin = window.convertPoint(fromScreen: CaretBadge.origin(for: .below(line)))
            let badge = NSHostingView(rootView: BadgeView())
            badge.frame = NSRect(origin: origin, size: BadgeView.size)
            root.addSubview(badge)
        }
        return root
    }

    private static func located(in textView: NSTextView, at caret: Int) -> NSRect? {
        let text = textView.string as NSString
        return CaretLocator.caretLine(
            at: caret,
            characterBounds: { location in
                guard location < text.length else { return nil }
                return textView.accessibilityFrame(for: NSRange(location: location, length: 1))
            },
            character: { location in
                location < text.length ? text.substring(with: NSRange(location: location, length: 1)) : nil
            }
        )
    }

    private static func drawCaret(in textView: NSTextView, at caret: Int) {
        guard let layout = textView.layoutManager, let container = textView.textContainer else { return }
        let glyph = layout.glyphIndexForCharacter(at: caret - 1)
        let line = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        let x = layout.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container).maxX
        let origin = textView.textContainerOrigin
        let bar = NSView(frame: NSRect(x: origin.x + x, y: origin.y + line.minY, width: 2, height: line.height))
        bar.wantsLayer = true
        bar.layer?.backgroundColor = NSColor.systemRed.cgColor
        textView.addSubview(bar)
    }
}
