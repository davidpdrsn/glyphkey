import AppKit
import SwiftUI
import os

private let log = Logger(subsystem: "com.davidpdrsn.glyphkey", category: "caret")

/// A small bubble under the caret that shows the mode is on.
@MainActor final class CaretBadge {
    private lazy var panel: NSPanel = {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: BadgeView.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true
        )
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = NSHostingView(rootView: BadgeView())
        return panel
    }()

    /// Puts the badge under the caret's line, so it doesn't cover the text being written.
    func show() {
        let anchor = Caret.screenRect()
        panel.setFrameOrigin(NSPoint(x: anchor.minX, y: anchor.minY - BadgeView.size.height - 4))
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }
}

struct BadgeView: View {
    static let size = CGSize(width: 30, height: 24)

    var body: some View {
        Text("⌘")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: Self.size.width, height: Self.size.height)
            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// Finds the caret through the Accessibility API. Falls back to the focused element,
/// then to the mouse, since many apps don't report the caret.
@MainActor enum Caret {
    /// In Cocoa screen coordinates, origin at the bottom left.
    static func screenRect() -> NSRect {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.1)
        if let element: AXUIElement = attribute(system, kAXFocusedUIElementAttribute) {
            if let rect = caretRect(in: element) ?? frame(of: element) { return flipped(rect) }
        }
        log.debug("no focused element, using the mouse")
        let mouse = NSEvent.mouseLocation
        return NSRect(x: mouse.x, y: mouse.y, width: 0, height: 0)
    }

    /// The caret as a zero-width rect as tall as its line. Many apps give an empty
    /// selection no height, so this measures a character next to the caret instead.
    private static func caretRect(in element: AXUIElement) -> CGRect? {
        guard let rangeValue: AXValue = attribute(element, kAXSelectedTextRangeAttribute) else { return nil }
        var range = CFRange()
        guard AXValueGetValue(rangeValue, .cfRange, &range) else { return nil }

        if let caret = bounds(of: range, in: element) {
            log.debug("caret from selection: \(caret.debugDescription, privacy: .public)")
            return CGRect(x: caret.minX, y: caret.minY, width: 0, height: caret.height)
        }
        if let next = bounds(of: CFRange(location: range.location, length: 1), in: element) {
            log.debug("caret from next character: \(next.debugDescription, privacy: .public)")
            return CGRect(x: next.minX, y: next.minY, width: 0, height: next.height)
        }
        // The character before a caret at the start of a line is the newline, which sits on
        // the line above.
        let previous = CFRange(location: range.location - 1, length: 1)
        if range.location > 0, string(in: previous, of: element) != "\n",
           let rect = bounds(of: previous, in: element) {
            log.debug("caret from previous character: \(rect.debugDescription, privacy: .public)")
            return CGRect(x: rect.maxX, y: rect.minY, width: 0, height: rect.height)
        }
        log.debug("no caret bounds")
        return nil
    }

    /// The bounds of a range, or nil when the app reports none or a rect without height.
    private static func bounds(of range: CFRange, in element: AXUIElement) -> CGRect? {
        var range = range
        guard let rangeValue = AXValueCreate(.cfRange, &range) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString, rangeValue, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(value as! AXValue, .cgRect, &rect), rect.height >= 4 else { return nil }
        return rect
    }

    private static func string(in range: CFRange, of element: AXUIElement) -> String? {
        var range = range
        guard let rangeValue = AXValueCreate(.cfRange, &range) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString, rangeValue, &value) == .success else { return nil }
        return value as? String
    }

    private static func frame(of element: AXUIElement) -> CGRect? {
        guard let position: AXValue = attribute(element, kAXPositionAttribute),
              let size: AXValue = attribute(element, kAXSizeAttribute) else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(size, .cgSize, &extent) else { return nil }
        return CGRect(origin: origin, size: extent)
    }

    private static func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }

    /// Accessibility uses top-left screen coordinates, Cocoa bottom-left.
    private static func flipped(_ rect: CGRect) -> NSRect {
        let height = NSScreen.screens.first?.frame.height ?? 0
        return NSRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }
}
