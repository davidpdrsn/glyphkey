set shell := ["/usr/bin/env", "-u", "DEVELOPER_DIR", "-u", "SDKROOT", "zsh", "-euo", "pipefail", "-c"]

sdk_flags := "-Xswiftc -Xclang-linker -Xswiftc -isysroot -Xswiftc -Xclang-linker -Xswiftc " + `/usr/bin/env -u DEVELOPER_DIR -u SDKROOT /usr/bin/xcrun --show-sdk-path`
app := home_directory() / "Applications/Glyphkey.app"
# Signing with a real identity keeps the Accessibility grant across rebuilds. An ad-hoc
# signature changes with every build, and macOS then asks for the grant again.
identity := "Apple Development: David Pedersen (65X87NL8ZH)"

build:
    swift build {{ sdk_flags }}

test:
    swift test {{ sdk_flags }}

# Render a scenario to a PNG without showing anything on screen. See Render.swift.
render scenario out:
    swift build {{ sdk_flags }}
    "$(swift build --show-bin-path)/Glyphkey" --render {{ scenario }} {{ out }}

install:
    swift build -c release {{ sdk_flags }}
    rm -rf .build/AppIcon.iconset && mkdir -p .build/AppIcon.iconset
    for size in 16 32 128 256 512; do \
      "$(swift build -c release --show-bin-path)/Glyphkey" --render-icon $size .build/AppIcon.iconset/icon_${size}x${size}.png; \
      "$(swift build -c release --show-bin-path)/Glyphkey" --render-icon $((size * 2)) .build/AppIcon.iconset/icon_${size}x${size}@2x.png; \
    done
    iconutil -c icns .build/AppIcon.iconset -o .build/AppIcon.icns
    pkill -x Glyphkey || true
    rm -rf "{{ app }}"
    mkdir -p "{{ app }}/Contents/MacOS" "{{ app }}/Contents/Resources"
    cp "$(swift build -c release --show-bin-path)/Glyphkey" "{{ app }}/Contents/MacOS/"
    cp Support/Info.plist "{{ app }}/Contents/"
    cp .build/AppIcon.icns "{{ app }}/Contents/Resources/"
    codesign --force --sign "{{ identity }}" "{{ app }}"
    open "{{ app }}"
