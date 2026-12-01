import AppKit

/// Draws the app icon: a keycap with ⌘ on a dark rounded square.
@MainActor enum AppIcon {
    static func write(size: Int, to url: URL) {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw(in: CGFloat(size))
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }

    private static func draw(in side: CGFloat) {
        // macOS icons leave a margin around the rounded square.
        let tile = NSRect(x: 0, y: 0, width: side, height: side).insetBy(dx: side * 0.1, dy: side * 0.1)
        let tilePath = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)
        NSGradient(starting: NSColor(calibratedRed: 0.27, green: 0.30, blue: 0.37, alpha: 1),
                   ending: NSColor(calibratedRed: 0.11, green: 0.12, blue: 0.15, alpha: 1))!
            .draw(in: tilePath, angle: -90)

        let cap = tile.insetBy(dx: tile.width * 0.2, dy: tile.width * 0.2)
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width: 0, height: -side * 0.02)
        shadow.shadowBlurRadius = side * 0.03
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.5)
        NSGraphicsContext.saveGraphicsState()
        shadow.set()
        let capPath = NSBezierPath(roundedRect: cap, xRadius: cap.width * 0.16, yRadius: cap.width * 0.16)
        NSColor(calibratedWhite: 0.92, alpha: 1).setFill()
        capPath.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: .white, ending: NSColor(calibratedWhite: 0.86, alpha: 1))!
            .draw(in: NSBezierPath(roundedRect: cap.insetBy(dx: cap.width * 0.06, dy: cap.width * 0.06),
                                   xRadius: cap.width * 0.12, yRadius: cap.width * 0.12), angle: -90)

        let font = NSFont.systemFont(ofSize: cap.height * 0.55, weight: .medium)
        let glyph = NSAttributedString(string: "⌘", attributes: [
            .font: font,
            .foregroundColor: NSColor(calibratedWhite: 0.18, alpha: 1),
        ])
        let bounds = glyph.boundingRect(with: cap.size, options: [.usesLineFragmentOrigin, .usesFontLeading])
        glyph.draw(at: NSPoint(x: cap.midX - bounds.width / 2, y: cap.midY - bounds.height / 2))
    }
}
