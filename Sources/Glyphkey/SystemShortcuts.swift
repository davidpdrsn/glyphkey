import CoreGraphics
import Foundation

// Private WindowServer calls. AltTab uses the same ones to take over ⌘Tab.
@_silgen_name("CGSIsSymbolicHotKeyEnabled")
private func CGSIsSymbolicHotKeyEnabled(_ hotKey: Int32) -> Bool

@_silgen_name("CGSSetSymbolicHotKeyEnabled")
private func CGSSetSymbolicHotKeyEnabled(_ hotKey: Int32, _ enabled: Bool) -> Int32

/// Turns off the system's own shortcuts, such as ⌘Tab, ⌘Space and the screenshot keys,
/// so they reach the event tap while capturing. The disabled ids are written to disk
/// first, so a crash can't leave them off: the next launch turns them back on.
@MainActor final class SystemShortcuts {
    private let stateFile: URL
    private var disabled: [Int32] = []

    init(dataDirectory: URL) {
        stateFile = dataDirectory.appending(path: "disabled-system-shortcuts.json")
    }

    func disable() {
        let ids = (Int32(0)..<512).filter { CGSIsSymbolicHotKeyEnabled($0) }
        try? JSONEncoder().encode(ids).write(to: stateFile, options: .atomic)
        for id in ids { _ = CGSSetSymbolicHotKeyEnabled(id, false) }
        disabled = ids
    }

    func restore() {
        for id in disabled { _ = CGSSetSymbolicHotKeyEnabled(id, true) }
        disabled = []
        try? FileManager.default.removeItem(at: stateFile)
    }

    /// Turns back on what a previous run left off.
    func restoreLeftovers() {
        guard let data = try? Data(contentsOf: stateFile),
              let ids = try? JSONDecoder().decode([Int32].self, from: data) else { return }
        disabled = ids
        restore()
    }
}
