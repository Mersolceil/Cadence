#!/bin/bash
set -eu
cd "$(dirname "$0")"
dst="${CADENCE_DEST:-$HOME/Applications/Cadence.app}"
[[ ! -e "$dst" ]] || { echo "已存在 ${dst}，未覆盖"; exit 1; }
pkg=.work/Cadence.app
mkdir -p "$pkg/Contents/MacOS" "$pkg/Contents/Resources" "$(dirname "$dst")"
swiftc -O -module-cache-path .work/modules -parse-as-library Cadence.swift Appearance.swift Worker.swift -o "$pkg/Contents/MacOS/Cadence"
icons=.work/Cadence.iconset
mkdir -p "$icons"
swift -module-cache-path .work/modules Icon.swift .work/icon.png
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" .work/icon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
  sips -z "$((size*2))" "$((size*2))" .work/icon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$pkg/Contents/Resources/Cadence.icns"
cp assistant.py "$pkg/Contents/Resources/"
cat > "$pkg/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.cadence.pinyin</string>
<key>CFBundleIconFile</key><string>Cadence</string>
<key>CFBundleName</key><string>Cadence</string>
<key>CFBundleExecutable</key><string>Cadence</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.2.1</string>
<key>CFBundleVersion</key><string>13</string>
</dict></plist>
PLIST
codesign --force --sign - "$pkg"
ditto "$pkg" "$dst"
codesign --verify --strict "$dst"
