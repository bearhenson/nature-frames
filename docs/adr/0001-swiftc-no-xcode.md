# 0001. A native Swift app built with swiftc

Date: 2026-12-13 · Status: Accepted

## Context
A "screen saver you can click" needs full-screen windows above everything, idle detection, a menu-bar button and Mac services such as Vision and Apple Maps. A true `.saver` screen saver was tried first (kept in `saver-legacy/`) but can't open links or take clicks. Scott isn't a Swift developer, so the project has to stay simple to build.

## Decision
A native AppKit app plus a small idle helper app, built by `build.sh` with `swiftc` from the Command Line Tools. No Xcode project, Swift packages or CocoaPods.

## Consequences
- One command builds it and `./install.sh` installs it; nothing else to set up.
- Full access to macOS: screen-saver-level windows, Vision, MapKit, `CLGeocoder`, AppleScript for Spotify.
- No Xcode niceties (previews, the asset catalog, automatic signing); the build script sets the bundle details by hand.
- Mac only. The website, Pale Blue · Web, serves iPhone, iPad and other computers.
