#!/bin/bash
# scripts/check-windows.sh — Check Windows script.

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
