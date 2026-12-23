#!/bin/bash
set -eu
cd "$(dirname "$0")"
umask 077
dest="$HOME/Library/Rime"
app="$HOME/Library/Input Methods/Squirrel.app"
for entry in "$HOME/Applications/Cadence.app" "$dest" "$app" "/Library/Input Methods/Squirrel.app";do
  if [[ -e "$entry" || -L "$entry" ]];then echo "已有 ${entry}，停止以保护现有安装。";exit 1;fi
done
bash prepare.sh
swiftc register.swift -o .work/register
bash build-app.sh
mkdir "$dest"
rsync -a --exclude='build/' --exclude='Applications/' --exclude='.cadence-*' --exclude='*.userdb*' --exclude='installation.yaml' --exclude='user.yaml' --exclude='sync/' .work/config/ "$dest/"
chmod 700 "$dest"
mkdir -p "$HOME/Library/Input Methods"
ditto .work/pkg/Payload/Squirrel.app "$app"
.work/register
open -g "$app"
if ! .work/register --check; then
  echo "请从简体中文列表添加鼠须管。"
  open "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"
  exit 1
fi
echo "请选择菜单栏的鼠须管简体。第一次部署词库需要一点时间。"
open "$HOME/Applications/Cadence.app"
