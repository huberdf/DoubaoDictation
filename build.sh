#!/bin/bash
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

APP_NAME="豆包听写"
EXECUTABLE="XiaoGuangBiao"
BUNDLE="${APP_NAME}.app"

echo "正在编译 ${APP_NAME}..."

swiftc \
    Sources/main.swift \
    Sources/FloatingPanel.swift \
    Sources/SpeechManager.swift \
    Sources/ContentView.swift \
    Sources/GlobalHotkey.swift \
    -o "${EXECUTABLE}" \
    -target arm64-apple-macos14.0 \
    -framework Cocoa \
    -framework SwiftUI \
    -framework Speech \
    -framework AVFoundation \
    -framework Carbon

rm -rf "${BUNDLE}"
mkdir -p "${BUNDLE}/Contents/MacOS"
mkdir -p "${BUNDLE}/Contents/Resources"
mv "${EXECUTABLE}" "${BUNDLE}/Contents/MacOS/"
cp Resources/Info.plist "${BUNDLE}/Contents/"
cp Resources/AppIcon.icns "${BUNDLE}/Contents/Resources/" 2>/dev/null || true

codesign --force --deep --sign - "${BUNDLE}" 2>/dev/null || true

echo "构建成功！"
echo "应用位置: ${DIR}/${BUNDLE}"
echo ""
echo "运行: open \"${DIR}/${BUNDLE}\""
