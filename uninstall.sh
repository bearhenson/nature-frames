#!/bin/bash
# Removes everything install.sh added (the app, the idle helper and its settings).
LABEL=local.natureframes.idle
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
pkill -x "Nature Frames" 2>/dev/null
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
rm -rf "/Applications/Nature Frames.app" "$HOME/Applications/Nature Frames.app" "$HOME/Library/Application Support/Nature Frames" "$HOME/Library/Caches/Nature Frames"
defaults delete local.natureframes 2>/dev/null
echo "Nature Frames removed."
