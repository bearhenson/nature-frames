#!/bin/bash
# Removes everything install.sh added (the app, the idle helper and its settings).
LABEL=local.natureframes.idle
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
pkill -x "Pale Blue" 2>/dev/null
pkill -x "Nature Frames" 2>/dev/null   # its old name
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
rm -rf "/Applications/Pale Blue.app" "$HOME/Applications/Pale Blue.app" "$HOME/Library/Application Support/Pale Blue" "$HOME/Library/Caches/Pale Blue" "/Applications/Nature Frames.app" "$HOME/Library/Application Support/Nature Frames" "$HOME/Library/Caches/Nature Frames"
defaults delete local.natureframes 2>/dev/null
echo "Pale Blue removed."
