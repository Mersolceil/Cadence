#!/bin/bash
set -eu
cd "$(dirname "$0")"
dst="$HOME/Applications/Cadence.app"
[[ ! -e "$dst" ]] || { echo "已存在 $dst，未覆盖"; exit 1; }
pkg=.work/Cadence.app
mkdir -p "$pkg/Contents/MacOS" "$pkg/Contents/Resources" "$HOME/Applications"
swiftc -parse-as-library Cadence.swift -o "$pkg/Contents/MacOS/Cadence"
cp assistant.py "$pkg/Contents/Resources/"
cat > "$pkg/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.cadence.pinyin</string>
<key>CFBundleName</key><string>Cadence</string>
<key>CFBundleExecutable</key><string>Cadence</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2</string>
<key>CFBundleVersion</key><string>2</string>
</dict></plist>
PLIST
codesign --force --sign - "$pkg"
ditto "$pkg" "$dst"
codesign --verify --strict "$dst"
