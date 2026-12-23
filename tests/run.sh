#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app="$PWD/.work/pkg/Payload/Squirrel.app/Contents"
lib="$app/Frameworks"
[[ -f .work/rime_api.h ]] || curl -fsSL https://raw.githubusercontent.com/rime/librime/master/src/rime_api.h -o .work/rime_api.h
clang -I.work tests/check.c "$lib/librime.1.dylib" -Wl,-rpath,"$lib" -o .work/check
.work/check "$app/SharedSupport" "$PWD/.work/config" "$lib/rime-plugins/librime-lua.dylib"
