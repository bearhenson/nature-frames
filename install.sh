#!/bin/bash
# Builds and installs Pale Blue:
#   /Applications/Pale Blue.app        full-screen slideshow streamed from Unsplash
#   ~/Library/LaunchAgents/local.natureframes.idle.plist
#                                          opens the app after IDLE seconds idle,
#                                          and shows the menu-bar button
#
# Usage: ./install.sh [IDLE_SECONDS]     (0 = don't start on idle)
#   With no number, the idle time already chosen in Settings is kept
#   (90 seconds on a first install). It can be changed any time in Settings.
#
# No photos are stored: the app loads them from Unsplash as it goes. It reads
# UNSPLASH_ACCESS_KEY from this folder's .env file.
set -euo pipefail
cd "$(dirname "$0")"

IDLE="${1:-}"
LABEL=local.natureframes.idle
APP_DEST="/Applications/Pale Blue.app"
AGENT="$HOME/Library/LaunchAgents/$LABEL.plist"
ENV_FILE="$(pwd)/.env"

./build.sh

# Stop a running copy before replacing it.
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
pkill -x "Pale Blue" 2>/dev/null || true
# Pale Blue was called Nature Frames: remove the old copy so only one is left.
pkill -x "Nature Frames" 2>/dev/null || true
rm -rf "/Applications/Nature Frames.app"

rm -rf "$APP_DEST"
cp -R "build/Pale Blue.app" "$APP_DEST"
codesign --force --deep --sign - "$APP_DEST" 2>&1 | grep -v "replacing existing signature" || true
echo "Installed: $APP_DEST"

# Tell the app where the .env file is (the key itself is never copied).
defaults write local.natureframes EnvFile "$ENV_FILE"

# The idle time lives in the app's settings; the helper reads it from there.
if [ -n "$IDLE" ]; then
  defaults write local.natureframes IdleSeconds -float "$IDLE"
elif ! defaults read local.natureframes IdleSeconds >/dev/null 2>&1; then
  defaults write local.natureframes IdleSeconds -float 90
fi

# The helper always runs, so "Never" can be switched back on in Settings.
mkdir -p "$(dirname "$AGENT")"
  cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>
    <string>$APP_DEST/Contents/Library/Pale Blue Helper.app/Contents/MacOS/paleblue-idle</string>
    <string>$APP_DEST</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Interactive</string>
</dict></plist>
PLIST
launchctl bootstrap "gui/$(id -u)" "$AGENT"
IDLE_NOW="$(defaults read local.natureframes IdleSeconds)"
if [ "${IDLE_NOW%.*}" = "0" ]; then
  echo "Idle start: off (turn it on in Settings)"
else
  echo "Idle start: after ${IDLE_NOW%.*} seconds without input (change it in Settings)"
fi

# The installed app is all that is needed; drop the build folder so
# Spotlight and Launchpad only find the installed app.
rm -rf build
