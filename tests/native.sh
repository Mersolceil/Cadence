#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
bundle=.work/Probe.app/Contents
mkdir -p "$bundle/MacOS"
cat > "$bundle/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.cadence.probe</string>
<key>CFBundleExecutable</key><string>Probe</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
swiftc tests/InputContext.swift -o "$bundle/MacOS/Probe"
"$bundle/MacOS/Probe"
