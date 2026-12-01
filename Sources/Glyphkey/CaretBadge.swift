import AppKit
import GlyphkeyCore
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

    func show() {
        panel.setFrameOrigin(Self.origin(for: Caret.anchor()))
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }

    /// In Cocoa screen coordinates, on the screen the anchor is on.
    static func origin(for anchor: BadgeAnchor) -> NSPoint {
        let point = switch anchor {
        case .below(let rect), .window(let rect): NSPoint(x: rect.midX, y: rect.midY)
        case .mouse(let point): point
        }
        let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
        return BadgePlacement.origin(for: anchor, size: BadgeView.size, screen: screen?.visibleFrame ?? .infinite)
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

/// Finds the caret of the focused element through the Accessibility API. Falls back to
/// the element's frame, then to the mouse, since many apps don't report text bounds.
@MainActor enum Caret {
    /// Where the badge goes for the focused element.
    static func anchor() -> BadgeAnchor {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.1)
        guard let element: AXUIElement = attribute(system, kAXFocusedUIElementAttribute) else {
            // Apps that don't expose their controls to Accessibility report no focused element.
            if let app: AXUIElement = attribute(system, kAXFocusedApplicationAttribute),
               let window: AXUIElement = attribute(app, kAXFocusedWindowAttribute),
               let frame = frame(of: window) {
                log.notice("no focused element, using the focused window \(frame.debugDescription, privacy: .public)")
                return .window(flipped(frame))
            }
            log.notice("no focused element or window, using the mouse")
            return .mouse(NSEvent.mouseLocation)
        }
        let role: String = attribute(element, kAXRoleAttribute) ?? "unknown"
        if let caret = caretLine(in: element) {
            log.notice("\(role, privacy: .public): caret line \(caret.debugDescription, privacy: .public)")
            return .below(flipped(caret))
        }
        if textRoles.contains(role), let frame = frame(of: element) {
            log.notice("\(role, privacy: .public): no caret, using the field \(frame.debugDescription, privacy: .public)")
            return .below(flipped(frame))
        }
        // Apps that don't expose their text fields to Accessibility report the window itself.
        let window: AXUIElement? = role == kAXWindowRole ? element : attribute(element, kAXWindowAttribute)
        if let window, let frame = frame(of: window) {
            log.notice("\(role, privacy: .public): no text field, using the window \(frame.debugDescription, privacy: .public)")
            return .window(flipped(frame))
        }
        log.notice("\(role, privacy: .public): no caret, field or window, using the mouse")
        return .mouse(NSEvent.mouseLocation)
    }

    private static let textRoles: Set<String> = [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole]

    static func caretLine(in element: AXUIElement) -> CGRect? {
        guard let selection: AXValue = attribute(element, kAXSelectedTextRangeAttribute) else { return nil }
        var range = CFRange()
        guard AXValueGetValue(selection, .cfRange, &range) else { return nil }
        return CaretLocator.caretLine(
            at: range.location,
            characterBounds: { location in
                guard let value = parameterized(element, kAXBoundsForRangeParameterizedAttribute, CFRange(location: location, length: 1)),
                      CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
                var rect = CGRect.zero
                return AXValueGetValue(value as! AXValue, .cgRect, &rect) ? rect : nil
            },
            character: { location in
                parameterized(element, kAXStringForRangeParameterizedAttribute, CFRange(location: location, length: 1)) as? String
            }
        )
    }

    static func frame(of element: AXUIElement) -> CGRect? {
        guard let position: AXValue = attribute(element, kAXPositionAttribute),
              let size: AXValue = attribute(element, kAXSizeAttribute) else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(size, .cgSize, &extent) else { return nil }
        return CGRect(origin: origin, size: extent)
    }

    static func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }

    private static func parameterized(_ element: AXUIElement, _ name: String, _ range: CFRange) -> CFTypeRef? {
        var range = range
        guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, name as CFString, parameter, &value) == .success else { return nil }
        return value
    }

    /// Accessibility uses top-left screen coordinates, Cocoa bottom-left.
    private static func flipped(_ rect: CGRect) -> NSRect {
        let height = NSScreen.screens.first?.frame.height ?? 0
        return NSRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }
}
