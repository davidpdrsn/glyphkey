# Glyphkey

Type keyboard shortcuts as symbols on macOS.

<img src="docs/demo.gif" width="560" alt="Typing ⇧⌘S and ⌘Q into a text field with Glyphkey">

## Use

In any text field, press ⌃⌥⌘K, then the shortcut, such as ⇧⌘S. Glyphkey types `⇧⌘S`. Press ⌃⌥⌘K again to cancel.

Change the trigger in the settings window, which opens when you launch the app.

Glyphkey needs the Accessibility permission to read and type keys.

## Build

Requires macOS 15, Xcode and [just](https://github.com/casey/just).

```sh
just install   # build, install to ~/Applications and launch
just test      # unit tests
just demo      # render docs/demo.gif (needs ffmpeg)
```

`just install` signs with the identity in `justfile`. Change it to your own.
