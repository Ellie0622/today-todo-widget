#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BUILD="$ROOT/build"
BUNDLE="$BUILD/Today 待办.app"
SDK="$(xcrun --show-sdk-path)"

if [ ! -f "$ROOT/Resources/AppIcon.icns" ]; then
  echo "缺少 Resources/AppIcon.icns，请先运行 scripts/make_icon.py 生成图标。" >&2
  exit 1
fi

mkdir -p "$BUILD"
rm -rf "$BUNDLE"

echo "==> 编译 Apple Silicon 版本"
swiftc Sources/TodayWidget/*.swift \
  -o "$BUILD/TodayWidget-arm64" \
  -target arm64-apple-macos14.0 \
  -sdk "$SDK" \
  -framework AppKit

echo "==> 编译 Intel 版本"
swiftc Sources/TodayWidget/*.swift \
  -o "$BUILD/TodayWidget-x86_64" \
  -target x86_64-apple-macos14.0 \
  -sdk "$SDK" \
  -framework AppKit

echo "==> 合并为通用二进制"
lipo -create "$BUILD/TodayWidget-arm64" "$BUILD/TodayWidget-x86_64" -output "$BUILD/TodayWidget"

echo "==> 组装 App"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
cp "$BUILD/TodayWidget" "$BUNDLE/Contents/MacOS/TodayWidget"
cp "$ROOT/Resources/Info.plist" "$BUNDLE/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$BUNDLE/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$BUNDLE/Contents/PkgInfo"
chmod +x "$BUNDLE/Contents/MacOS/TodayWidget"

echo "==> Ad-hoc 签名"
codesign --force --deep --sign - "$BUNDLE" >/dev/null
codesign --verify --deep --strict "$BUNDLE"

echo "完成：$BUNDLE"
echo "支持架构：$(lipo -archs "$BUNDLE/Contents/MacOS/TodayWidget")"
