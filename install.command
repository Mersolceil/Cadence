#!/bin/bash
set -eu
cd "$(dirname "$0")"
umask 077
dest="$HOME/Library/Rime"
app="$HOME/Library/Input Methods/Squirrel.app"
for entry in "$dest" "$app" "/Library/Input Methods/Squirrel.app";do
  if [[ -e "$entry" || -L "$entry" ]];then echo "已有 $entry，停止以保护现有安装。";exit 1;fi
done
bash prepare.sh
swiftc register.swift -o .work/register
mkdir "$dest"
rsync -a --exclude='*.userdb*' --exclude='installation.yaml' --exclude='user.yaml' --exclude='sync/' .work/config/ "$dest/"
chmod 700 "$dest"
mkdir -p "$HOME/Library/Input Methods"
ditto .work/pkg/Payload/Squirrel.app "$app"
.work/register
.work/register --check
