# Changelog

Changes people can see, newest first. Pale Blue is built from `main` with no version numbers, so entries are grouped by the day they were merged, in the [Keep a Changelog](https://keepachangelog.com) style. When you merge a change people will notice, add a line under today's date (start the section if it isn't there).

## 2026-12-19

### Added
- An About tab in Settings: why Pale Blue exists, how the name comes from Carl Sagan's "pale blue dot", and links to his words and Voyager's photo, as on the website.
- The date, time and weather can fade away a few seconds after each new photo (Settings › Screen › Fade the date, time and weather), so the photo fills the screen.

### Fixed
- The controls now fade away a few seconds after you stop using the mouse or keyboard, even when the pointer is left resting on ‹, › or Play after a click.

## 2026-12-18

### Added
- A ring around the Pause button fills up until the next photo while the slideshow plays.
- Zen mode's sound can play outside Zen mode (Play it outside Zen mode too).
- A ✕ button in the top-left corner closes Pale Blue, shown with the other controls.

### Changed
- ‹ and › sit beside the Pause button in the middle instead of at the screen edges.
- Settings is split into four tabs (Photos, Zen & Sound, Screen, Favorites), and the categories fold to one line saying what's chosen, as on the website.

### Fixed
- The 👎 button lines up right under the ♥ button.

## 2026-12-17

### Added
- A check on pull requests that flags code changes without a CHANGELOG line (add the `no changelog` label for changes nobody will notice).

### Changed
- Renamed from Nature Frames to Pale Blue, with a new logo, app icon and brand guidelines. Settings, Favorites and links carry over, and the old folders move to "Pale Blue" on first launch.

## 2026-12-15

### Fixed
- The mini map shows for photos with a place name but no coordinates.

## 2026-12-14

### Added
- Zen mode: calming photos, a slower pace and calming sounds (ocean, rain, birdsong, soft tones and lo-fi beats), made on the Mac.
- Music from Spotify: a playlist for the slideshow and one for Zen mode, with shuffle and a clear on/off switch.
- A NASA category with NASA's own imagery (APOD, EPIC and the Image Library), with a short description, NASA credit and a Wikipedia link; a separate NASA (Unsplash) category.
- Weather in the corner from Open-Meteo, in °F or °C; clicking it opens Apple's Weather app.
- Sleep overnight: a black screen between chosen hours.
- Not for me (👎): hide a photo or a photographer for good.
- A menu-bar button to start the slideshow any time.
- Remove categories, click to hide the controls, and ‹ › buttons.

### Changed
- The last 100 photos are remembered for going back, even after the app closes.
- Your own search categories show in Title Case.

### Fixed
- The app launches again after the menu-bar button was added.

## 2026-12-13

### Added
- First release as Nature Frames: a full-screen Unsplash slideshow that opens when the Mac is idle.
- Categories mixed together, transitions, an idle-time setting, and a "Play for" time before the Mac's screen saver takes over.
- Where each photo was taken, with a small map and the local time there.
- A cache of recent photos for when Unsplash is unavailable.
- Save the photo on screen, and ♥ Favorites with a Favorites-only slideshow, export and import.
- Location guesses for photos with none, only when the viewer asks, with a confidence.
- Your own categories: any word, searched on Unsplash.
- Smart drift toward the photo's subject, panning wide photos on portrait displays, and one photo across every display as a panorama.
- An optional clock, an on-screen Pause / Play button, double-click to favorite and Space to pause.
