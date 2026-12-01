import AppKit
import GlyphkeyCore

/// Connects the event tap to the engine and carries out the engine's effects.
@MainActor final class AppController {
    let model: AppModel
    private var engine: Engine
    private let store: SettingsStore
    private let systemShortcuts: SystemShortcuts
    private let badge = CaretBadge()
    private lazy var tap = KeyboardTap { [unowned self] event in self.handle(event) }
    private var permissionTimer: Timer?

    init(store: SettingsStore) {
        self.store = store
        let settings = store.load()
        engine = Engine(trigger: settings.trigger)
        systemShortcuts = SystemShortcuts(dataDirectory: store.directory)
        model = AppModel(permission: AXIsProcessTrusted() ? .granted : .missing, trigger: settings.trigger)
        model.startRecording = { [unowned self] in
            engine.startRecordingTrigger()
            model.isRecording = engine.mode == .recordingTrigger
        }
        model.stopRecording = { [unowned self] in
            engine.stopRecordingTrigger()
            model.isRecording = false
        }
    }

    func start() {
        systemShortcuts.restoreLeftovers()
        let prompt = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        if AXIsProcessTrustedWithOptions(prompt), tap.start() {
            model.permission = .granted
            return
        }
        // macOS doesn't announce the grant, so check until it arrives.
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, AXIsProcessTrusted(), self.tap.start() else { return }
                self.model.permission = .granted
                self.permissionTimer?.invalidate()
            }
        }
    }

    func stop() {
        systemShortcuts.restore()
    }

    private func handle(_ event: InputEvent) -> Disposition {
        let reaction = engine.handle(event)
        for effect in reaction.effects { perform(effect) }
        return reaction.disposition
    }

    private func perform(_ effect: Effect) {
        switch effect {
        case .edit(let edit):
            TextTyper.apply(edit)
        case .captureStarted:
            systemShortcuts.disable()
            // Finding the caret asks the focused app, which can be slow. Return from the
            // tap callback first, or macOS disables a tap that takes too long.
            DispatchQueue.main.async { [weak self] in
                guard let self, case .capturing = self.engine.mode else { return }
                self.badge.show()
            }
        case .captureEnded:
            systemShortcuts.restore()
            badge.hide()
        case .triggerRecorded(let trigger):
            store.save(Settings(trigger: trigger))
            model.trigger = trigger
        case .recordingEnded:
            model.isRecording = false
        }
    }
}
