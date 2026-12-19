# Pale Blue architecture

How the app is put together, as of 18 December 2026. The README describes every feature, and CLAUDE.md's Map says what each source file holds; this page is how the parts fit. Big choices and why we made them are in `docs/adr/`; how it looks and behaves on screen is in `DESIGN.md`.

## The big picture

Pale Blue is a native macOS app in Swift and AppKit, built with `swiftc` from the Command Line Tools (no Xcode project, no packages). It has two programs:

- **The app** (`Sources/App/`): a full-screen slideshow of photos streamed from Unsplash and NASA, one window per display at screen-saver level, closed only by Esc or the ✕ button.
- **The idle helper** (`Sources/Watcher/`, `paleblue-idle`): a small background app run by a LaunchAgent. It watches for idle time, shows the menu-bar button, and opens the app.

## The parts

| Area | Files | What it does |
| --- | --- | --- |
| Window and screens | `main.swift`, `SlideshowView.swift` | Windows per display or one panorama, drift and transitions, credit, controls, history, keyboard and mouse |
| Photo stream | `Feed.swift`, `Unsplash.swift`, `NASA.swift` | One pool per category, refilled 30 photos per request, dealt in a shuffled turn; preloading, rate limits and offline fallback |
| On disk | `PhotoCache.swift`, `History.swift`, `Favorites.swift`, `Hidden.swift` | The last 100 photos and upcoming ones, the ← history, ♥ Favorites, and 👎 hidden photos and photographers |
| Around the photo | `Focus.swift`, `WorldCard.swift`, `Weather.swift`, `LocationGuess.swift`, `Saver.swift` | Smart drift toward the subject, the map and local time, weather, on-click location guesses, and saving a photo |
| Modes | `Zen.swift`, `Bedtime.swift`, `Spotify.swift` | Zen mode and its synthesised sounds, the overnight sleep schedule, and Spotify playlists |
| Settings | `Settings.swift`, `SettingsPanel.swift`, `Rebrand.swift` | Saved settings (`UserDefaults`, domain `local.natureframes`), the panel (five tabs: Photos, Zen & Sound, Screen, Favorites, About), and the one-time move of old Nature Frames folders |
| Build and install | `build.sh`, `install.sh`, `uninstall.sh` | Build into `build/`; install to `/Applications` with the LaunchAgent; remove it all |

## How a photo reaches the screen

1. The helper sees the Mac has been idle for the chosen time (or the menu-bar button is clicked) and opens the app.
2. `Feed` deals the next photo from the category pools. A pool running low asks Unsplash for 30 more in one request (`/photos/random?query=`), or NASA for a batch of about 30 (APOD, the Image Library and EPIC). Photos fetched but not shown are saved in `upcoming.json`, so a launch doesn't cost requests.
3. `Focus` finds the photo's subject with Vision, off the main thread, so the drift can zoom toward it.
4. `SlideshowView` shows it with the chosen transition, a brief credit, and optionally the map, clock and weather.
5. `PhotoCache` keeps it among the last 100 for the ← history and for when Unsplash can't be reached.

## Where things are kept

- Settings: `UserDefaults` domain `local.natureframes` (the old name, kept on purpose).
- Cache: `~/Library/Caches/Pale Blue/Photos` (recent and upcoming photos, history) and `guesses-v2.json`.
- Favorites: `~/Library/Application Support/Pale Blue/favorites.json`.
- Saved photos: `~/Downloads/Pale Blue`.
- Keys: `.env` in the repo folder (gitignored). The app stores only the file's path (`EnvFile`).

## Outside services

| Service | Used for | Key | Limits we keep |
| --- | --- | --- | --- |
| Unsplash API | Photos and location clues | `.env` | 50 requests an hour, shared with the website: 30 photos a request, no per-photo calls |
| NASA (APOD, Image Library, EPIC) | The NASA category | `NASA_API_KEY` or `DEMO_KEY` for APOD only | Batched like Unsplash |
| Anthropic API | "Guess where this was taken" | `ANTHROPIC_API_KEY` | Only when the viewer clicks; answers cached |
| Open-Meteo | Weather and place lookup | None | At most every 15 minutes |
| Apple Maps, `CLGeocoder` | Map snapshots, place names, local time | None | Throttled |
| Spotify app | Playlists, through AppleScript | None | |

## Hosting and distribution

Built and installed from source with `./install.sh`; not distributed. Sharing it beyond Scott means a signed, notarized build on GitHub Releases (see the Hosting section of CLAUDE.md).

## Related projects

Pale Blue · Web is the website version, with its own code in `bearhenson/pale-blue-web`. The two share an Unsplash key and its hourly limit, the Favorites file format, and a parity section in their roadmaps.
