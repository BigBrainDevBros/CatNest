#!/bin/bash
# 在 Mac 上"假装是 Windows"做一遍类型检查（不生成程序）。
# 加上 -D WINSHIM 以后，共用代码不再 import AppKit，而是用 WinKit*.swift 里自己写的"仿 AppKit"，
# 后端用 WinStub.swift 里的空壳代替真正的 Win32 调用。
# 这样大部分 Windows 版的错误在 Mac 上就能发现；只有 WinBackend.swift（真正调 Win32 的部分）要到 Windows 上编译才知道。
set -euo pipefail
cd "$(dirname "$0")/.."
xcrun swiftc -typecheck -D WINSHIM -swift-version 5 -parse-as-library \
    -target "$(uname -m)-apple-macos13" \
    $(find Sources/CatNest -name '*.swift') > /tmp/catnest-check.log 2>&1 || true
if grep -q "error:" /tmp/catnest-check.log; then
    grep -E "error:" /tmp/catnest-check.log | sed -E 's#^.*/Sources/CatNest/##' | sort -u
    exit 1
fi
echo "Windows 类型检查通过"
