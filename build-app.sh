#!/bin/sh
# SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
# SPDX-License-Identifier: MIT

set -eu
cd "$(dirname "$0")"

if [ "$#" -eq 1 ] && [ "$1" = "--universal" ]; then
    set -- --arch arm64 --arch x86_64
elif [ "$#" -ne 0 ]; then
    echo "Usage: $0 [--universal]" >&2
    exit 2
fi

swift build -c release "$@"
bin_dir="$(swift build -c release "$@" --show-bin-path)"
app=".build/ChatFloat.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$bin_dir/ChatFloat" "$app/Contents/MacOS/ChatFloat"
install -m 644 LICENSE "$app/Contents/Resources/LICENSE"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>ChatFloat</string>
    <key>CFBundleIdentifier</key><string>io.github.luogu-gavinzhou.ChatFloat</string>
    <key>CFBundleName</key><string>ChatFloat</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.1.0</string>
    <key>CFBundleVersion</key><string>2</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
echo "Built $app"
