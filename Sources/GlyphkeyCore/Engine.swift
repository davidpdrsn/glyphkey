/// A key press as the event tap sees it.
public struct KeyPress: Equatable, Sendable {
    public var keyCode: UInt16
    public var combo: KeyCombo
    public var isRepeat: Bool

    public init(keyCode: UInt16, combo: KeyCombo, isRepeat: Bool = false) {
        self.keyCode = keyCode
        self.combo = combo
        self.isRepeat = isRepeat
    }
}

/// The hotkey that turns the mode on. It matches on the key code, so it keeps working
/// when the keyboard layout changes, and keeps the combo to show in settings.
public struct Trigger: Equatable, Codable, Sendable {
    public var keyCode: UInt16
    public var combo: KeyCombo

    public init(keyCode: UInt16, combo: KeyCombo) {
        self.keyCode = keyCode
        self.combo = combo
    }

    /// ⌃⌥⌘K
    public static let standard = Trigger(keyCode: 40, combo: KeyCombo([.control, .option, .command], .character("k")))

    func matches(_ press: KeyPress) -> Bool {
        press.keyCode == keyCode && press.combo.modifiers == combo.modifiers
    }
}

public enum InputEvent: Equatable, Sendable {
    case modifiersChanged(Set<Modifier>)
    case keyDown(KeyPress)
    case keyUp(keyCode: UInt16)
    case mouseDown
}

public enum Disposition: Equatable, Sendable {
    /// Let the event through to the focused app.
    case pass
    /// Drop the event so no app sees it.
    case swallow
    /// Hold the event back until the effects have reached the focused app, then let it
    /// through. A click must wait for the deletes, or they would land where it moves the caret.
    case passAfterEffects
}

public enum Effect: Equatable, Sendable {
    case edit(TextEdit)
    case captureStarted
    case captureEnded
    case triggerRecorded(Trigger)
    case recordingEnded
}

public struct Reaction: Equatable, Sendable {
    public var disposition: Disposition
    public var effects: [Effect]

    public init(_ disposition: Disposition, _ effects: [Effect] = []) {
        self.disposition = disposition
        self.effects = effects
    }
}

/// Decides what every keyboard and mouse event does. It has no side effects: the app carries out
/// the effects it returns.
public struct Engine: Sendable {
    public enum Mode: Equatable, Sendable {
        case idle
        /// Writing a combo into the focused field.
        case capturing(Capture)
        /// Waiting for a new trigger from settings.
        case recordingTrigger
    }

    public struct Capture: Equatable, Sendable {
        public enum Phase: Equatable, Sendable {
            /// The trigger's modifiers are still held. Echoing them would write the trigger.
            case waitingForRelease
            /// Every key was released once, so held modifiers are the user's combo.
            case live
        }

        public var phase: Phase
        /// What the capture has written before the caret so far.
        public var written: String

        public init(phase: Phase, written: String) {
            self.phase = phase
            self.written = written
        }
    }

    public private(set) var mode: Mode = .idle
    public var trigger: Trigger
    /// Keys whose key down the engine swallowed. Their repeats and key up are swallowed
    /// too, so an app never sees half a key press.
    private var swallowedKeys: Set<UInt16> = []

    public init(trigger: Trigger) {
        self.trigger = trigger
    }

    public mutating func startRecordingTrigger() {
        guard mode == .idle else { return }
        mode = .recordingTrigger
    }

    public mutating func stopRecordingTrigger() {
        guard mode == .recordingTrigger else { return }
        mode = .idle
    }

    public mutating func handle(_ event: InputEvent) -> Reaction {
        switch event {
        case .keyUp(let keyCode):
            return swallowedKeys.remove(keyCode) == nil ? Reaction(.pass) : Reaction(.swallow)
        case .keyDown(let press) where press.isRepeat && swallowedKeys.contains(press.keyCode):
            return Reaction(.swallow)
        case .keyDown(let press):
            let reaction = handleKeyDown(press)
            if reaction.disposition == .swallow { swallowedKeys.insert(press.keyCode) }
            return reaction
        case .modifiersChanged(let modifiers):
            return handleModifiersChanged(modifiers)
        case .mouseDown:
            return handleMouseDown()
        }
    }

    /// A click moves the caret or focus, so the combo would go somewhere else. Cancel.
    private mutating func handleMouseDown() -> Reaction {
        switch mode {
        case .idle, .recordingTrigger:
            return Reaction(.pass)
        case .capturing(let capture):
            mode = .idle
            guard let edit = TextEdit.from(capture.written, to: "") else { return Reaction(.pass, [.captureEnded]) }
            return Reaction(.passAfterEffects, [.edit(edit), .captureEnded])
        }
    }

    private mutating func handleKeyDown(_ press: KeyPress) -> Reaction {
        switch mode {
        case .idle:
            guard !press.isRepeat, trigger.matches(press) else { return Reaction(.pass) }
            mode = .capturing(Capture(phase: .waitingForRelease, written: ""))
            return Reaction(.swallow, [.captureStarted])

        case .capturing(let capture):
            mode = .idle
            let final = trigger.matches(press) ? "" : press.combo.text
            let edit = TextEdit.from(capture.written, to: final).map(Effect.edit)
            return Reaction(.swallow, (edit.map { [$0] } ?? []) + [.captureEnded])

        case .recordingTrigger:
            if press.combo == KeyCombo([], .named(.escape)) {
                mode = .idle
                return Reaction(.swallow, [.recordingEnded])
            }
            // A trigger without modifiers would take a key away from typing.
            guard !press.combo.modifiers.isEmpty else { return Reaction(.swallow) }
            mode = .idle
            trigger = Trigger(keyCode: press.keyCode, combo: press.combo)
            return Reaction(.swallow, [.triggerRecorded(trigger), .recordingEnded])
        }
    }

    private mutating func handleModifiersChanged(_ modifiers: Set<Modifier>) -> Reaction {
        switch mode {
        case .idle:
            return Reaction(.pass)
        case .recordingTrigger:
            return Reaction(.swallow)
        case .capturing(var capture):
            switch capture.phase {
            case .waitingForRelease:
                if modifiers.isEmpty { capture.phase = .live }
                mode = .capturing(capture)
                return Reaction(.swallow)
            case .live:
                let text = Modifier.text(modifiers)
                let edit = TextEdit.from(capture.written, to: text)
                capture.written = text
                mode = .capturing(capture)
                return Reaction(.swallow, edit.map { [.edit($0)] } ?? [])
            }
        }
    }
}
