import CoreGraphics

/// What the badge is placed by, from the most to the least exact. All rects are in
/// Cocoa screen coordinates, origin at the bottom left.
public enum BadgeAnchor: Equatable, Sendable {
    /// The caret's line, or the focused text field when the app doesn't report the caret.
    /// The badge goes under it, so it doesn't cover the text being written.
    case below(CGRect)
    /// The focused window, when the app reports no text field. The badge goes inside it,
    /// at the bottom center.
    case window(CGRect)
    /// The mouse, when the app reports nothing.
    case mouse(CGPoint)
}

public enum BadgePlacement {
    static let gap: CGFloat = 4

    /// The badge's origin, kept inside `screen`, the visible frame of the anchor's screen.
    public static func origin(for anchor: BadgeAnchor, size: CGSize, screen: CGRect) -> CGPoint {
        let origin: CGPoint
        switch anchor {
        case .below(let rect):
            let below = rect.minY - size.height - gap
            // Near the bottom of the screen, go above rather than on top of the text.
            let y = below >= screen.minY ? below : rect.maxY + gap
            origin = CGPoint(x: rect.minX, y: y)
        case .window(let rect):
            origin = CGPoint(x: rect.midX - size.width / 2, y: rect.minY + 16)
        case .mouse(let point):
            origin = CGPoint(x: point.x + 12, y: point.y - size.height - 12)
        }
        return CGPoint(
            x: min(max(origin.x, screen.minX), screen.maxX - size.width),
            y: min(max(origin.y, screen.minY), screen.maxY - size.height)
        )
    }
}
