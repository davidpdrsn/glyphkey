import AppKit
import os

private let log = Logger(subsystem: "com.davidpdrsn.glyphkey", category: "probe")

/// Logs what an app reports to Accessibility, using Glyphkey's Accessibility permission.
/// Agents without that permission run `just probe <pid>`, which posts `notification`
/// and prints the log. It logs roles, frames and the
/// caret, not text.
@MainActor final class AccessibilityProbe {
    static let notification = Notification.Name("com.davidpdrsn.glyphkey.probe")

    /// Posts the notification for the running Glyphkey to answer.
    static func request(pid: pid_t) {
        DistributedNotificationCenter.default().postNotificationName(notification, object: String(pid), userInfo: nil, deliverImmediately: true)
    }

    private var observer: NSObjectProtocol?

    func start() {
        observer = DistributedNotificationCenter.default().addObserver(forName: Self.notification, object: nil, queue: .main) { note in
            guard let pid = (note.object as? String).flatMap(pid_t.init) else { return }
            MainActor.assumeIsolated { Self.probe(pid) }
        }
    }

    private static func probe(_ pid: pid_t) {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard let focused: AXUIElement = Caret.attribute(app, kAXFocusedUIElementAttribute) else {
            log.notice("pid \(pid): no focused element")
            return
        }
        log.notice("pid \(pid) focused: \(describe(focused), privacy: .public)")
        if let caret = Caret.caretLine(in: focused) {
            log.notice("pid \(pid) caret line: \(caret.debugDescription, privacy: .public)")
        } else {
            log.notice("pid \(pid) caret line: none")
        }
        if let window: AXUIElement = Caret.attribute(app, kAXFocusedWindowAttribute) {
            var lines: [String] = []
            tree(window, depth: 0, into: &lines)
            log.notice("pid \(pid) focused window tree:\n\(lines.joined(separator: "\n"), privacy: .public)")
        }
    }

    private static func describe(_ element: AXUIElement) -> String {
        let role: String = Caret.attribute(element, kAXRoleAttribute) ?? "?"
        var parts = [role]
        if let subrole: String = Caret.attribute(element, kAXSubroleAttribute) { parts.append(subrole) }
        if let frame = Caret.frame(of: element) { parts.append("frame \(frame)") }
        if let focused: Bool = Caret.attribute(element, kAXFocusedAttribute), focused { parts.append("focused") }
        if let selection: AXValue = Caret.attribute(element, kAXSelectedTextRangeAttribute) {
            var range = CFRange()
            if AXValueGetValue(selection, .cfRange, &range) { parts.append("selection \(range.location)+\(range.length)") }
        }
        if let count: Int = Caret.attribute(element, kAXNumberOfCharactersAttribute) { parts.append("\(count) characters") }
        return parts.joined(separator: " ")
    }

    /// The whole tree, to a limited depth and size.
    private static func tree(_ element: AXUIElement, depth: Int, into lines: inout [String]) {
        guard depth < 12, lines.count < 300 else { return }
        lines.append(String(repeating: "  ", count: depth) + describe(element))
        let children: [AXUIElement] = Caret.attribute(element, kAXChildrenAttribute) ?? []
        for child in children { tree(child, depth: depth + 1, into: &lines) }
    }
}
