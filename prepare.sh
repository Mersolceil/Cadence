#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .work
ice=.work/ice
rev=a324536f15d62f0f46315c4ee93f58d01d294342
if [[ ! -d $ice ]]; then
  git init -q "$ice"
  git -C "$ice" fetch --depth=1 https://github.com/iDvel/rime-ice.git "$rev"
  git -C "$ice" checkout -q --detach FETCH_HEAD
fi
[[ $(git -C "$ice" rev-parse HEAD) == "$rev" ]]
[[ -f .work/s.pkg ]] || curl -fL https://github.com/rime/squirrel/releases/download/1.1.2/Squirrel-1.1.2.pkg -o .work/s.pkg
echo '614746013212937623d5bbab9901e9c43d1ec937aa32307d6b6092a05e308287  .work/s.pkg' | shasum -a 256 -c -
[[ -d .work/pkg ]] || pkgutil --expand-full .work/s.pkg .work/pkg
codesign --verify --deep --strict .work/pkg/Payload/Squirrel.app
out=.work/config
mkdir -p "$out"
cp -R "$ice"/{cn_dicts,en_dicts,lua,opencc,LICENSE,default.yaml,squirrel.yaml,rime_ice.*yaml,radical_pinyin.*yaml,melt_eng.*yaml,symbols_v.yaml} "$out/"
head -n 4 "$ice/custom_phrase.txt" > "$out/custom_phrase.txt"
cp -R profile/ "$out/"
