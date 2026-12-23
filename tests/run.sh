#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app="$PWD/.work/pkg/Payload/Squirrel.app/Contents"
lib="$app/Frameworks"
[[ -f .work/rime_api.h ]] || curl -fsSL https://raw.githubusercontent.com/rime/librime/master/src/rime_api.h -o .work/rime_api.h
clang -I.work tests/check.c "$lib/librime.1.dylib" -Wl,-rpath,"$lib" -o .work/check
stub="$PWD/.work/config/Applications/Cadence.app/Contents/MacOS"
mkdir -p "$stub"
install -m 755 tests/offline-worker "$stub/Cadence"
cp -R profile/ .work/config/
cfg=.work/config/rime_ice.custom.yaml
trap 'cp profile/rime_ice.custom.yaml "$cfg"' EXIT
sed -i '' 's|"cadence/inline": false|"cadence/inline": true|' "$cfg"
HOME="$PWD/.work/config" CADENCE_OFFLINE_TEST=1 .work/check "$app/SharedSupport" "$PWD/.work/config" "$lib/rime-plugins/librime-lua.dylib"
