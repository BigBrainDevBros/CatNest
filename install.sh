#!/bin/bash
# install.sh — Install script.

set -euo pipefail

REPO="BigBrainDevBros/CatNest"
API_URL="https://api.github.com/repos/$REPO/releases/latest"
URL="$(curl -fsSL "$API_URL" | python3 -c '
import json, re, sys
data = json.load(sys.stdin)
for asset in data.get("assets", []):
    url = asset.get("browser_download_url", "")
    if re.search(r"/CatNest[^/]*\.zip$", url):
        print(url)
        break
' 2>/dev/null || true)"
if [ -z "$URL" ]; then
  echo "error: could not resolve latest CatNest release zip from $API_URL" >&2
  exit 1
fi

if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 13 ]; then
    echo "CatNest 需要 macOS 13 或更新的系统。"
    exit 1
fi

DEST="${CATNEST_DIR:-/Applications}"
[ -w "$DEST" ] || DEST="$HOME/Applications"
mkdir -p "$DEST"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "正在下载 CatNest…"
curl -fsSL "$URL" -o "$TMP/CatNest.zip"
ditto -x -k "$TMP/CatNest.zip" "$TMP"

osascript -e 'tell application id "com.catnest.app" to quit' >/dev/null 2>&1 || true
sleep 1

rm -rf "$DEST/CatNest.app"
mv "$TMP/CatNest.app" "$DEST/"
xattr -dr com.apple.quarantine "$DEST/CatNest.app" 2>/dev/null || true

echo "装好了：$DEST/CatNest.app"
if [ -z "${CATNEST_NO_OPEN:-}" ]; then
    open "$DEST/CatNest.app"
    echo "猫会从屏幕上方掉到 Dock 上，菜单栏会出现一个猫爪图标。右键猫可以打开面板。"
fi
