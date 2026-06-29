#!/bin/bash
# Build WinkDraw and package it as a signed .app bundle.
# Usage: ./build.sh [run]
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="WinkDraw"
BUNDLE_ID="com.winkdraw.app"
CONFIG="release"
APP="build/${APP_NAME}.app"

echo "▶ Compiling ($CONFIG)…"
swift build -c "$CONFIG"

BIN="$(swift build -c "$CONFIG" --show-bin-path)/${APP_NAME}"

echo "▶ Assembling ${APP}…"
rm -rf "$APP"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "$BIN" "${APP}/Contents/MacOS/${APP_NAME}"

cat > "${APP}/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>            <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>     <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>      <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>      <string>${BUNDLE_ID}</string>
    <key>CFBundleVersion</key>         <string>1</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundlePackageType</key>     <string>APPL</string>
    <key>LSMinimumSystemVersion</key>  <string>14.0</string>
    <key>LSUIElement</key>             <true/>
    <key>NSCameraUsageDescription</key>
    <string>WinkDraw uses the webcam to track your finger and detect winks so you can draw on screen.</string>
    <key>NSHighResolutionCapable</key> <true/>
</dict>
</plist>
PLIST

echo "▶ Code signing (ad-hoc)…"
codesign --force --deep --sign - "$APP"

echo "✓ Built ${APP}"

if [[ "${1:-}" == "run" ]]; then
    echo "▶ Launching…"
    open "$APP"
fi
