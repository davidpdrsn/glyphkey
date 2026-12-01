import AppKit
import GlyphkeyCore
import SwiftUI

/// The `demo` render scenario: the frames of the README's GIF. It feeds scripted key
/// events to the real Engine and applies its effects to a text view, as the app would,
/// and writes a PNG per step plus `frames.txt`, an ffmpeg concat list with each
/// frame's duration.
@MainActor enum Demo {
    private enum Step {
        /// Types text one character at a time, outside capture.
        case type(String)
        /// Holds `modifiers` and presses `key`, then releases everything.
        case chord(Set<Modifier>, key: String, keyCode: UInt16)
        case pause(Double)
    }

    private static let k: UInt16 = 40
    private static let script: [Step] = [
        .pause(0.8),
        .type("Save all with "),
        .chord([.control, .option, .command], key: "k", keyCode: k),
        .chord([.shift, .command], key: "s", keyCode: 1),
        .type(" and quit with "),
        .chord([.control, .option, .command], key: "k", keyCode: k),
        .chord([.command], key: "q", keyCode: 12),
        .type("."),
        .pause(2.5),
    ]

    private static let size = NSSize(width: 560, height: 130)

    static func record(to directory: URL) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        let recorder = Recorder(directory: directory)
        for step in script { recorder.run(step) }
        recorder.finish()
    }

    @MainActor private final class Recorder {
        let directory: URL
        let window: NSWindow
        let textView: NSTextView
        let caret = NSView()
        let badge = NSHostingView(rootView: BadgeView())
        let keycast = NSHostingView(rootView: KeycastView(keys: ""))
        var engine = Engine(trigger: .standard)
        var frames: [(file: String, duration: Double)] = []

        init(directory: URL) {
            self.directory = directory
            window = NSWindow(
                contentRect: NSRect(origin: NSPoint(x: 200, y: 200), size: size),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.title = "Notes"
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
            window.ignoresMouseEvents = true
            let root = NSView(frame: NSRect(origin: .zero, size: size))
            window.contentView = root

            textView = NSTextView(frame: NSRect(x: 16, y: 60, width: size.width - 32, height: size.height - 76))
            textView.font = .systemFont(ofSize: 22)
            textView.drawsBackground = false
            root.addSubview(textView)

            caret.wantsLayer = true
            caret.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
            textView.addSubview(caret)
            badge.isHidden = true
            root.addSubview(badge)
            keycast.frame = NSRect(x: 0, y: 12, width: size.width, height: 36)
            root.addSubview(keycast)
            window.orderFrontRegardless()
        }

        func run(_ step: Step) {
            switch step {
            case .pause(let seconds):
                capture(seconds)
            case .type(let text):
                for character in text {
                    let press = KeyPress(keyCode: 0, combo: KeyCombo([], .character(String(character))))
                    if engine.handle(.keyDown(press)).disposition == .pass {
                        textView.string += String(character)
                    }
                    capture(0.06)
                }
            case .chord(let modifiers, let key, let keyCode):
                let combo = KeyCombo(modifiers, .character(key))
                // Pressed one at a time, in menu order, as a hand would.
                var held: Set<Modifier> = []
                for modifier in Modifier.allCases where modifiers.contains(modifier) {
                    held.insert(modifier)
                    send(.modifiersChanged(held), keys: Modifier.text(held))
                    capture(0.15)
                }
                send(.keyDown(KeyPress(keyCode: keyCode, combo: combo)), keys: combo.text)
                capture(0.7)
                send(.keyUp(keyCode: keyCode), keys: Modifier.text(modifiers))
                send(.modifiersChanged([]), keys: "")
                capture(0.5)
            }
        }

        private func send(_ event: InputEvent, keys: String) {
            keycast.rootView = KeycastView(keys: keys)
            for effect in engine.handle(event).effects {
                switch effect {
                case .edit(let edit):
                    textView.string = String(textView.string.dropLast(edit.deleteCount)) + edit.insert
                case .captureStarted:
                    badge.isHidden = false
                case .captureEnded:
                    badge.isHidden = true
                case .triggerRecorded, .recordingEnded:
                    break
                }
            }
        }

        private func capture(_ duration: Double) {
            placeCaret()
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            let file = String(format: "%03d.png", frames.count)
            let process = Process()
            process.executableURL = URL(filePath: "/usr/sbin/screencapture")
            process.arguments = ["-x", "-o", "-l", String(window.windowNumber), directory.appending(path: file).path]
            try? process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                FileHandle.standardError.write(Data("screencapture failed; it needs the Screen Recording permission\n".utf8))
                exit(1)
            }
            frames.append((file, duration))
        }

        /// Draws the caret and puts the badge under it, both from CaretLocator, as the app does.
        private func placeCaret() {
            let text = textView.string as NSString
            let location = text.length
            let line = CaretLocator.caretLine(
                at: location,
                characterBounds: { location in
                    guard location < text.length else { return nil }
                    return self.textView.accessibilityFrame(for: NSRange(location: location, length: 1))
                },
                character: { location in
                    location < text.length ? text.substring(with: NSRange(location: location, length: 1)) : nil
                }
            ) ?? emptyLine()
            let inWindow = window.convertFromScreen(line)
            let inText = textView.convert(inWindow, from: nil)
            caret.frame = NSRect(x: inText.minX, y: inText.minY, width: 2, height: inText.height)
            badge.frame = NSRect(
                origin: window.convertPoint(fromScreen: CaretBadge.origin(for: .below(line))),
                size: BadgeView.size
            )
        }

        /// The first line's rect when there is no text to measure.
        private func emptyLine() -> NSRect {
            let height = textView.layoutManager?.defaultLineHeight(for: textView.font!) ?? 26
            let origin = textView.textContainerOrigin
            let local = NSRect(x: origin.x + 5, y: origin.y, width: 0, height: height)
            return window.convertToScreen(textView.convert(local, to: nil))
        }

        func finish() -> Never {
            // The concat demuxer ignores the last entry's duration unless the file is listed again.
            var list = frames.map { "file '\($0.file)'\nduration \($0.duration)\n" }.joined()
            if let last = frames.last { list += "file '\(last.file)'\n" }
            do {
                try list.write(to: directory.appending(path: "frames.txt"), atomically: true, encoding: .utf8)
                exit(0)
            } catch {
                exit(1)
            }
        }
    }
}

/// The keys held down, so the GIF shows what was pressed.
private struct KeycastView: View {
    var keys: String

    var body: some View {
        Text(keys)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .opacity(keys.isEmpty ? 0 : 1)
    }
}
