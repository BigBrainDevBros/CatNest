#!/bin/bash
# 把 CatNest 打包成可以双击运行、可以发给朋友的 CatNest.app（外加一个 zip）。
# 用法：在 CatNest 文件夹里运行  ./scripts/build-app.sh
set -euo pipefail

cd "$(dirname "$0")/.."            # 切到项目根目录

APP_NAME="CatNest"
VERSION="0.1.0"
BUNDLE_ID="com.catnest.app"         # 以后注册了 Apple 开发者账号，改成你自己的反向域名
MIN_MACOS="13.0"
OUT="build"
APP="$OUT/$APP_NAME.app"

echo "▶ 1/5 编译 Apple Silicon (arm64) 版本"
swift build -c release --triple "arm64-apple-macosx$MIN_MACOS"
ARM_BIN="$(swift build -c release --triple "arm64-apple-macosx$MIN_MACOS" --show-bin-path)/$APP_NAME"

echo "▶ 2/5 编译 Intel (x86_64) 版本，然后合并成通用二进制"
mkdir -p "$OUT"
if swift build -c release --triple "x86_64-apple-macosx$MIN_MACOS"; then
    X86_BIN="$(swift build -c release --triple "x86_64-apple-macosx$MIN_MACOS" --show-bin-path)/$APP_NAME"
    lipo -create "$ARM_BIN" "$X86_BIN" -output "$OUT/$APP_NAME-universal"
    BIN="$OUT/$APP_NAME-universal"
else
    echo "  (Intel 版本编译失败，只打包 Apple Silicon 版本)"
    BIN="$ARM_BIN"
fi

echo "▶ 3/5 组装 $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"

# Info.plist：告诉 macOS 这个 App 叫什么、图标是哪个、要不要在 Dock 显示……
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>               <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>        <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>         <string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key>         <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>        <string>APPL</string>
    <key>CFBundleShortVersionString</key> <string>$VERSION</string>
    <key>CFBundleVersion</key>            <string>1</string>
    <key>CFBundleIconFile</key>           <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>     <string>$MIN_MACOS</string>
    <!-- LSUIElement = true：不在 Dock 显示图标，只在菜单栏出现 -->
    <key>LSUIElement</key>                <true/>
    <key>NSHighResolutionCapable</key>    <true/>
    <key>NSHumanReadableCopyright</key>   <string>CatNest v$VERSION</string>
</dict>
</plist>
PLIST

echo "▶ 4/5 生成图标"
ICONSET="$OUT/AppIcon.iconset"
rm -rf "$ICONSET"
"$APP/Contents/MacOS/$APP_NAME" --iconset "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "▶ 5/5 签名并压缩"
# "-" = ad-hoc 签名：不需要开发者账号，但朋友第一次打开时 macOS 会拦一下（见 README）
codesign --force --sign - "$APP"
codesign --verify --verbose "$APP"
rm -f "$OUT/$APP_NAME-$VERSION.zip"
ditto -c -k --keepParent "$APP" "$OUT/$APP_NAME-$VERSION.zip"   # ditto 打包能保留签名信息

echo
echo "✅ 完成："
echo "   App: $(pwd)/$APP"
echo "   Zip: $(pwd)/$OUT/$APP_NAME-$VERSION.zip   ← 发给朋友这个"
lipo -info "$APP/Contents/MacOS/$APP_NAME"
