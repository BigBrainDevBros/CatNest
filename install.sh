#!/bin/bash
# CatNest 一行安装脚本。
# 做的事情：下载最新版 → 校验 → 解压到"应用程序"文件夹 → 打开。不需要管理员密码。
# 用 curl 下载的文件不会被 macOS 打上"来自网络"的标记，所以打开时不会被拦。
# 只用 macOS 自带的工具（curl、shasum、ditto），不需要 python3。
#
# 可选环境变量：
#   CATNEST_DIR       安装到哪个文件夹（默认 /Applications，没写权限就用 ~/Applications）
#   CATNEST_BASE_URL  从别的地址下载（镜像），该地址下要有 CatNest.zip 和 CatNest.sha256
#   CATNEST_NO_OPEN   设了就装完不自动打开
set -euo pipefail

REPO="BigBrainDevBros/CatNest"
BASE_URL="${CATNEST_BASE_URL:-https://github.com/$REPO/releases/latest/download}"
BASE_URL="${BASE_URL%/}"

fail() {
  echo "" >&2
  echo "安装失败：$1" >&2
  echo "Install failed: $2" >&2
  exit 1
}

network_hint() {
  echo "" >&2
  echo "多半是网络连不上 GitHub（中国大陆常见）。可以：" >&2
  echo "  1. 开代理后重新运行这行命令；" >&2
  echo "  2. 或者到 https://github.com/$REPO/releases/latest 手动下载 CatNest.zip，解压后把 CatNest.app 拖进\"应用程序\"。" >&2
  echo "Most likely GitHub is unreachable from this network. Use a proxy and retry, or download CatNest.zip manually from the page above." >&2
}

# 带重试的下载：网络抖一下不至于直接失败
fetch() {
  curl -fL --retry 3 --retry-delay 2 --connect-timeout 15 -sS "$1" -o "$2"
}

# 需要 macOS 13 或更新
MACOS_VERSION="$(sw_vers -productVersion)"
if [ "${MACOS_VERSION%%.*}" -lt 13 ]; then
  fail "CatNest 需要 macOS 13 或更新的系统，这台 Mac 是 $MACOS_VERSION。" \
       "CatNest needs macOS 13 or later (this Mac runs $MACOS_VERSION)."
fi

# 装到 /Applications；没有写权限就装到个人的"应用程序"文件夹
DEST="${CATNEST_DIR:-/Applications}"
[ -w "$DEST" ] || DEST="$HOME/Applications"
mkdir -p "$DEST"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "正在下载 CatNest…"
if ! fetch "$BASE_URL/CatNest.zip" "$TMP/CatNest.zip"; then
  network_hint
  fail "下载 $BASE_URL/CatNest.zip 没成功。" "could not download $BASE_URL/CatNest.zip."
fi

# 校验文件没下坏、没被换掉。新版本发布时会带 CatNest.sha256；
# 老版本只有 CatNest-<版本>.sha256，就从"最新版本"跳转地址里读出版本号再找。
EXPECTED=""
if fetch "$BASE_URL/CatNest.sha256" "$TMP/sum" 2>/dev/null; then
  EXPECTED="$(awk '{print $1; exit}' "$TMP/sum")"
elif [ -z "${CATNEST_BASE_URL:-}" ]; then
  TAG_URL="$(curl -fsSIL -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" 2>/dev/null || true)"
  TAG="${TAG_URL##*/}"
  if [ -n "$TAG" ] && fetch "$BASE_URL/CatNest-${TAG#v}.sha256" "$TMP/sum" 2>/dev/null; then
    EXPECTED="$(awk '{print $1; exit}' "$TMP/sum")"
  fi
fi
if [ -n "$EXPECTED" ]; then
  ACTUAL="$(shasum -a 256 "$TMP/CatNest.zip" | awk '{print $1}')"
  if [ "$ACTUAL" != "$EXPECTED" ]; then
    fail "下载的文件校验不对（可能没下完整），请重新运行。" "checksum mismatch, please run the installer again."
  fi
else
  echo "（没找到校验文件，跳过校验）"
fi

if ! ditto -x -k "$TMP/CatNest.zip" "$TMP/app" || [ ! -d "$TMP/app/CatNest.app" ]; then
  fail "压缩包里没有 CatNest.app，可能没下完整，请重新运行。" "the zip did not contain CatNest.app."
fi

# 如果旧版本正在运行，先让它正常退出（会自动存档）
osascript -e 'tell application id "com.catnest.app" to quit' >/dev/null 2>&1 || true
sleep 1

rm -rf "$DEST/CatNest.app"
mv "$TMP/app/CatNest.app" "$DEST/"
xattr -dr com.apple.quarantine "$DEST/CatNest.app" 2>/dev/null || true

echo "装好了：$DEST/CatNest.app"
if [ -z "${CATNEST_NO_OPEN:-}" ]; then
  open "$DEST/CatNest.app"
  echo "猫会从屏幕上方掉到 Dock 上，菜单栏会出现一个猫爪图标。右键猫可以打开面板。"
fi
