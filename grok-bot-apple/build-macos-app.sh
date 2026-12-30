#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

echo "==> 编译 Grok Bot Apple Universal SwiftUI (Release)..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/GrokBotApp"
APP_BUNDLE="${SCRIPT_DIR}/dist/Grok Bot.app"
rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"

cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/GrokBotApp"
cp "${SCRIPT_DIR}/Resources/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"

# Ad-hoc sign so macOS allows local launch & notifications cleanly
codesign --force --deep --sign - "${APP_BUNDLE}" 2>/dev/null || true

echo ""
echo "✅ macOS 原生 SwiftUI App 已打包完成："
echo "   ${APP_BUNDLE}"
echo "   双击打开或运行: open \"${APP_BUNDLE}\""
