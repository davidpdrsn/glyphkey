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

# Render docs/demo.gif from the demo scenario's frames.
demo:
    swift build {{ sdk_flags }}
    rm -rf .build/demo && mkdir -p .build/demo docs
    "$(swift build --show-bin-path)/Glyphkey" --render demo .build/demo
    ffmpeg -y -loglevel error -f concat -i .build/demo/frames.txt \
      -vf "split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=none" \
      -fps_mode vfr docs/demo.gif

# Ask the running Glyphkey to log what the app with this pid reports to Accessibility,
# then print the log. Glyphkey has the permission, so this works from any shell.
probe pid:
    swift build {{ sdk_flags }} >/dev/null
    "$(swift build --show-bin-path)/Glyphkey" --probe {{ pid }}
    sleep 1
    /usr/bin/log show --last 10s --predicate 'subsystem == "com.davidpdrsn.glyphkey" AND category == "probe"' --info --style compact

install:
    swift build -c release {{ sdk_flags }}
    rm -rf .build/AppIcon.iconset && mkdir -p .build/AppIcon.iconset
    for size in 16 32 128 256 512; do \
      sips -z $size $size Support/AppIcon.png --out .build/AppIcon.iconset/icon_${size}x${size}.png >/dev/null; \
      sips -z $((size * 2)) $((size * 2)) Support/AppIcon.png --out .build/AppIcon.iconset/icon_${size}x${size}@2x.png >/dev/null; \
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
