# Glyphkey

A macOS app that writes keyboard shortcuts as symbols. In a text field, press the trigger (⌃⌥⌘K by default), then a combo such as ⇧⌘S, and Glyphkey types `⇧⌘S`.

Use the justfile:

- `just test` runs the unit tests in `Tests/GlyphkeyCoreTests`.
- `just render <scenario> <out.png>` draws a view off screen. Scenarios are listed in `Sources/Glyphkey/Render.swift`.
- `just demo` renders `docs/demo.gif`, the README's GIF, from the `demo` scenario in `Sources/Glyphkey/Demo.swift`.
- `just install` builds a release, installs it to `~/Applications/Glyphkey.app`, signs it with the Apple Development identity and launches it.
- `just probe <pid>` asks the running Glyphkey to log what that app reports to Accessibility: the focused element, the caret and the focused window's tree. Use it to see why the badge misses the caret in an app, since agents don't have the Accessibility permission.

## Layout

- `Sources/GlyphkeyCore`: pure logic. `Engine` is the state machine that turns key events into a disposition (pass or swallow) and effects. `KeyCombo` renders combos as text.
- `Sources/Glyphkey`: AppKit. `KeyboardTap` feeds the engine from a CGEventTap. `AppController` carries out effects: `TextTyper` types edits, `SystemShortcuts` turns system shortcuts off while capturing, `CaretBadge` shows the mode indicator.

Don't test by driving the keyboard or launching the app while the user works. Put logic in `GlyphkeyCore` and test it there.
