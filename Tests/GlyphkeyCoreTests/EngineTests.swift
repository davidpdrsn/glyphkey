import GlyphkeyCore
import Testing

private let kKey: UInt16 = 40
private let sKey: UInt16 = 1

private func press(_ keyCode: UInt16, _ key: Key, _ modifiers: Set<Modifier>, repeat isRepeat: Bool = false) -> InputEvent {
    .keyDown(KeyPress(keyCode: keyCode, combo: KeyCombo(modifiers, key), isRepeat: isRepeat))
}

private let triggerDown = press(kKey, .character("k"), [.control, .option, .command])

/// An engine that has seen the trigger and the release of its modifiers.
private func liveEngine() -> Engine {
    var engine = Engine(trigger: .standard)
    _ = engine.handle(triggerDown)
    _ = engine.handle(.keyUp(keyCode: kKey))
    _ = engine.handle(.modifiersChanged([]))
    return engine
}

@Suite struct RenderingTests {
    @Test func modifiersFollowMenuOrder() {
        #expect(KeyCombo([.command, .shift, .control, .option, .fn], .character("s")).text == "Fn⌃⌥⇧⌘S")
    }

    @Test func keyLabels() {
        #expect(KeyCombo([.command], .named(.returnKey)).text == "⌘↩")
        #expect(KeyCombo([.control], .named(.escape)).text == "⌃Esc")
        #expect(KeyCombo([.option], .function(5)).text == "⌥F5")
        #expect(KeyCombo([.shift, .command], .character("/")).text == "⇧⌘/")
    }

    @Test func layoutIndependentKeys() {
        #expect(Key(layoutIndependentKeyCode: 53) == .named(.escape))
        #expect(Key(layoutIndependentKeyCode: 122) == .function(1))
        #expect(Key(layoutIndependentKeyCode: 1) == nil)
    }
}

@Suite struct TextEditTests {
    @Test func appendsAfterCommonPrefix() {
        #expect(TextEdit.from("⇧", to: "⇧⌘") == TextEdit(deleteCount: 0, insert: "⌘"))
    }

    @Test func deletesBackToCommonPrefix() {
        #expect(TextEdit.from("⌃⇧", to: "⌃⌘") == TextEdit(deleteCount: 1, insert: "⌘"))
        #expect(TextEdit.from("Fn⌘", to: "") == TextEdit(deleteCount: 3, insert: ""))
    }

    @Test func equalTextNeedsNoEdit() {
        #expect(TextEdit.from("⌘", to: "⌘") == nil)
    }
}

@Suite struct EngineTests {
    @Test func otherKeysPassWhileIdle() {
        var engine = Engine(trigger: .standard)
        #expect(engine.handle(press(sKey, .character("s"), [.command])) == Reaction(.pass))
        #expect(engine.handle(.modifiersChanged([.command])) == Reaction(.pass))
    }

    @Test func triggerStartsCapture() {
        var engine = Engine(trigger: .standard)
        #expect(engine.handle(triggerDown) == Reaction(.swallow, [.captureStarted]))
        #expect(engine.handle(press(kKey, .character("k"), [.control, .option, .command], repeat: true)) == Reaction(.swallow))
        #expect(engine.handle(.keyUp(keyCode: kKey)) == Reaction(.swallow))
    }

    @Test func triggerModifiersAreNotWritten() {
        var engine = Engine(trigger: .standard)
        _ = engine.handle(triggerDown)
        #expect(engine.handle(.modifiersChanged([.control, .command])) == Reaction(.swallow))
        #expect(engine.handle(.modifiersChanged([])) == Reaction(.swallow))
        #expect(engine.mode == .capturing(.init(phase: .live, written: "")))
    }

    @Test func heldModifiersAreWrittenLive() {
        var engine = liveEngine()
        #expect(engine.handle(.modifiersChanged([.shift])) == Reaction(.swallow, [.edit(TextEdit(deleteCount: 0, insert: "⇧"))]))
        #expect(engine.handle(.modifiersChanged([.shift, .command])) == Reaction(.swallow, [.edit(TextEdit(deleteCount: 0, insert: "⌘"))]))
        #expect(engine.handle(.modifiersChanged([.control, .shift, .command])) == Reaction(.swallow, [.edit(TextEdit(deleteCount: 2, insert: "⌃⇧⌘"))]))
    }

    @Test func releasingModifiersRemovesThemAndKeepsCapturing() {
        var engine = liveEngine()
        _ = engine.handle(.modifiersChanged([.shift, .command]))
        #expect(engine.handle(.modifiersChanged([])) == Reaction(.swallow, [.edit(TextEdit(deleteCount: 2, insert: ""))]))
        #expect(engine.mode == .capturing(.init(phase: .live, written: "")))
    }

    @Test func keyCommitsCombo() {
        var engine = liveEngine()
        _ = engine.handle(.modifiersChanged([.shift, .command]))
        #expect(engine.handle(press(sKey, .character("s"), [.shift, .command])) == Reaction(.swallow, [.edit(TextEdit(deleteCount: 0, insert: "S")), .captureEnded]))
        #expect(engine.mode == .idle)
        #expect(engine.handle(press(sKey, .character("s"), [.shift, .command], repeat: true)) == Reaction(.swallow))
        #expect(engine.handle(.keyUp(keyCode: sKey)) == Reaction(.swallow))
        #expect(engine.handle(.modifiersChanged([])) == Reaction(.pass))
    }

    @Test func keyWithoutModifiersCommits() {
        var engine = liveEngine()
        #expect(engine.handle(press(53, .named(.escape), [])) == Reaction(.swallow, [.edit(TextEdit(deleteCount: 0, insert: "Esc")), .captureEnded]))
    }

    @Test func keyBeforeReleaseUsesItsOwnModifiers() {
        var engine = Engine(trigger: .standard)
        _ = engine.handle(triggerDown)
        #expect(engine.handle(press(sKey, .character("s"), [.control, .option, .command])) == Reaction(.swallow, [.edit(TextEdit(deleteCount: 0, insert: "⌃⌥⌘S")), .captureEnded]))
    }

    @Test func triggerAgainCancels() {
        var engine = Engine(trigger: .standard)
        _ = engine.handle(triggerDown)
        #expect(engine.handle(press(kKey, .character("k"), [.control, .option, .command])) == Reaction(.swallow, [.captureEnded]))
        #expect(engine.mode == .idle)
    }

    @Test func triggerAgainAfterWritingDeletesIt() {
        var engine = liveEngine()
        _ = engine.handle(.modifiersChanged([.control, .option, .command]))
        #expect(engine.handle(press(kKey, .character("k"), [.control, .option, .command])) == Reaction(.swallow, [.edit(TextEdit(deleteCount: 3, insert: "")), .captureEnded]))
    }

    @Test func recordsNewTrigger() {
        var engine = Engine(trigger: .standard)
        engine.startRecordingTrigger()
        #expect(engine.handle(press(sKey, .character("s"), [])) == Reaction(.swallow))
        let recorded = Trigger(keyCode: sKey, combo: KeyCombo([.shift, .command], .character("s")))
        #expect(engine.handle(press(sKey, .character("s"), [.shift, .command])) == Reaction(.swallow, [.triggerRecorded(recorded), .recordingEnded]))
        #expect(engine.trigger == recorded)
        #expect(engine.handle(press(sKey, .character("s"), [.shift, .command])) == Reaction(.swallow, [.captureStarted]))
    }

    @Test func escapeCancelsRecording() {
        var engine = Engine(trigger: .standard)
        engine.startRecordingTrigger()
        #expect(engine.handle(press(53, .named(.escape), [])) == Reaction(.swallow, [.recordingEnded]))
        #expect(engine.trigger == .standard)
        #expect(engine.mode == .idle)
    }

    @Test func clickCancels() {
        var engine = liveEngine()
        #expect(engine.handle(.mouseDown) == Reaction(.pass, [.captureEnded]))
        #expect(engine.mode == .idle)
    }

    @Test func clickDeletesWrittenModifiersBeforeItLandsAndCancels() {
        var engine = liveEngine()
        _ = engine.handle(.modifiersChanged([.command]))
        #expect(engine.handle(.mouseDown) == Reaction(.passAfterEffects, [.edit(TextEdit(deleteCount: 1, insert: "")), .captureEnded]))
        #expect(engine.mode == .idle)
    }

    @Test func clickPassesWhileIdle() {
        var engine = Engine(trigger: .standard)
        #expect(engine.handle(.mouseDown) == Reaction(.pass))
    }
}
