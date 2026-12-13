#!/bin/bash
# Builds and installs Nature Frames:
#   /Applications/Nature Frames.app        full-screen slideshow streamed from Unsplash
#   ~/Library/LaunchAgents/local.natureframes.idle.plist
#                                          opens the app after IDLE seconds idle
#
# Usage: ./install.sh [IDLE_SECONDS]     (default 90; 0 = don't start on idle)
#
# No photos are stored: the app loads them from Unsplash as it goes. It reads
# UNSPLASH_ACCESS_KEY from this folder's .env file.
set -euo pipefail
cd "$(dirname "$0")"

IDLE="${1:-90}"
LABEL=local.natureframes.idle
APP_DEST="/Applications/Nature Frames.app"
AGENT="$HOME/Library/LaunchAgents/$LABEL.plist"
ENV_FILE="$(pwd)/.env"

./build.sh

# Stop a running copy before replacing it.
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
pkill -x "Nature Frames" 2>/dev/null || true

rm -rf "$APP_DEST"
cp -R "build/Nature Frames.app" "$APP_DEST"
codesign --force --deep --sign - "$APP_DEST" 2>&1 | grep -v "replacing existing signature" || true
echo "Installed: $APP_DEST"

# Tell the app where the .env file is (the key itself is never copied).
defaults write local.natureframes EnvFile "$ENV_FILE"

if [ "$IDLE" != "0" ]; then
  mkdir -p "$(dirname "$AGENT")"
  cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>
    <string>$APP_DEST/Contents/MacOS/natureframes-idle</string>
    <string>$APP_DEST</string>
    <string>$IDLE</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Background</string>
</dict></plist>
PLIST
  launchctl bootstrap "gui/$(id -u)" "$AGENT"
  echo "Idle start: after $IDLE seconds without input"
else
  rm -f "$AGENT"
  echo "Idle start: off"
fi

# The installed app is all that is needed; drop the build folder so
# Spotlight and Launchpad only find the installed app.
rm -rf build
