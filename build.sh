#!/bin/bash
# Builds "Pale Blue.app" (with its idle watcher) into ./build.
# Needs only the Xcode Command Line Tools (swiftc).
# (The screen saver is set aside in saver-legacy/ for now.)
set -euo pipefail
cd "$(dirname "$0")"

OUT=build
rm -rf "$OUT"
mkdir -p "$OUT"
FLAGS=(-O -swift-version 5 -target "$(uname -m)-apple-macos14.0")

# --- App -------------------------------------------------------------------
APP="$OUT/Pale Blue.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc "${FLAGS[@]}" -o "$APP/Contents/MacOS/Pale Blue" Sources/App/*.swift
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"   # the Pale Blue app icon (brand/)
# The idle helper (and menu-bar button) is a small app of its own inside the
# app, with its own bundle ID: sharing the app's ID would make macOS think
# Pale Blue is already open, so it would never launch.
HELPER="$APP/Contents/Library/Pale Blue Helper.app"
mkdir -p "$HELPER/Contents/MacOS"
swiftc "${FLAGS[@]}" -o "$HELPER/Contents/MacOS/paleblue-idle" Sources/Watcher/main.swift
cat > "$HELPER/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.natureframes.idle</string>
  <key>CFBundleName</key><string>Pale Blue Helper</string>
  <key>CFBundleExecutable</key><string>paleblue-idle</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.natureframes</string>
  <key>CFBundleName</key><string>Pale Blue</string>
  <key>CFBundleDisplayName</key><string>Pale Blue</string>
  <key>CFBundleExecutable</key><string>Pale Blue</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Pale Blue plays the Spotify playlist you chose in Settings while the slideshow runs.</string>
</dict></plist>
PLIST

echo "Built: $APP"
