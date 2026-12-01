import AppKit
import SwiftUI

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
        let mouse = NSEvent.mouseLocation
        return NSRect(x: mouse.x, y: mouse.y, width: 0, height: 0)
    }

    private static func caretRect(in element: AXUIElement) -> CGRect? {
        guard let range: AXValue = attribute(element, kAXSelectedTextRangeAttribute) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString, range, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(value as! AXValue, .cgRect, &rect), rect != .zero else { return nil }
        return rect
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
