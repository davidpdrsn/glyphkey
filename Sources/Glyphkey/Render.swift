import AppKit
import GlyphkeyCore
import SwiftUI

/// `Glyphkey --render <scenario> <out.png>` draws a view with fixture data in a window
/// behind the desktop and captures it, so checking the UI doesn't disturb the screen.
/// Scenarios: settings, settings-missing, settings-recording, caret, and demo, which
/// writes the README's GIF frames to a directory (see Demo.swift).
@MainActor enum Render {
    static func run(scenario: String, output: URL) {
        if scenario == "caret" { renderCaretProof(to: output) }
        if scenario == "demo" { Demo.record(to: output) }
        NSApplication.shared.setActivationPolicy(.prohibited)
        let view: AnyView
        switch scenario {
        case "settings":
            view = AnyView(SettingsView(model: AppModel(permission: .granted, trigger: .standard)))
        case "settings-missing":
            view = AnyView(SettingsView(model: AppModel(permission: .missing, trigger: .standard)))
        case "settings-recording":
            let model = AppModel(permission: .granted, trigger: .standard)
            model.isRecording = true
            view = AnyView(SettingsView(model: model))
        default:
            FileHandle.standardError.write(Data("unknown scenario \(scenario)\n".utf8))
            exit(2)
        }

        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
        window.ignoresMouseEvents = true
        window.backgroundColor = .windowBackgroundColor
        window.contentView = hosting
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))

        write(hosting, window: window, to: output)
    }

    private static func renderCaretProof(to output: URL) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 10, height: 10), styleMask: [.borderless], backing: .buffered, defer: false)
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
        window.ignoresMouseEvents = true
        window.backgroundColor = .textBackgroundColor
        let root = CaretProof.build(in: window)
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        write(root, window: window, to: output)
    }

    private static func write(_ view: NSView, window: NSWindow, to output: URL) -> Never {
        let capture = Process()
        capture.executableURL = URL(filePath: "/usr/sbin/screencapture")
        capture.arguments = ["-x", "-o", "-l", String(window.windowNumber), output.path]
        try? capture.run()
        capture.waitUntilExit()
        if capture.terminationStatus == 0 { exit(0) }
        // screencapture needs the Screen Recording permission. Without it, draw the view
        // into a bitmap, which misses materials but shows the layout.
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
        view.cacheDisplay(in: view.bounds, to: rep)
        do {
            try rep.representation(using: .png, properties: [:])?.write(to: output)
            exit(0)
        } catch {
            exit(1)
        }
    }
}
