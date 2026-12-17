# 0004. Keep the Nature Frames identifiers after the rename

Date: 2026-12-17 · Status: Accepted

## Context
The app was renamed from Nature Frames to Pale Blue. Changing its hidden identifiers would wipe people's settings and Favorites, and break referral tags and Favorites files shared with the website.

## Decision
Only the visible name changes. These keep the old name on purpose: the defaults domain and bundle IDs `local.natureframes` and `local.natureframes.idle`, `utm_source=nature_frames`, the Favorites format `nature-frames-favorites`, and the `NatureFrames…` notification names. `Rebrand.swift` moves the old Application Support and Caches folders to "Pale Blue" on first launch.

## Consequences
- Settings, Favorites and links carry over with no work for the user.
- The code mixes old and new names, so CLAUDE.md lists which ones must never be renamed.
