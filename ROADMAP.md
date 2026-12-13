# Roadmap

Pick something, open a GitHub Issue for it, and build it with Claude.

## ✅ Milestone 0: Slideshow app (done)
- [x] Full-screen slideshow on every display, streamed from Unsplash (nothing stored on the Mac)
- [x] Slow drift and cross-fade between photos
- [x] Credit shows for about 3 seconds, then fades; the mouse brings it back with links
- [x] Links to the photographer, the photo and its category on Unsplash
- [x] Starts after the Mac is idle (LaunchAgent helper)
- [x] Settings: time on each photo, Unsplash categories, filters (Ansel Adams, Sepia, Moody, Faded Film, Vintage)
- [x] ← and → for the previous and next photo
- [x] Only Esc ends the slideshow, with an on-screen hint
- [x] The access key field is hidden from Settings (the key comes from `.env`)
- [x] Idle time before it starts, in Settings (1 minute to 1 hour, or Never)
- [x] The photo's location under the credit, with a link to Google Maps
- [x] Changing categories in Settings switches the slideshow right away
- [x] Several categories mix together from the first photo
- [x] Transition choice: Cross-fade, Fade to Black, Slide, Push, Zoom
- [x] A cache of the last 100 photos for when the hourly limit is used up or the Mac is offline
- [x] Photos fetched but not shown are kept for the next launch (fewer API requests)
- [x] "Play for" in Settings: how long before the Mac's screen saver takes over
- [x] Time on each photo in steps from 10 seconds to 30 minutes
- [x] Save button: the full-size photo plus a Markdown note of credits and links, in Downloads › Nature Frames
- [x] NASA category (NASA's own Unsplash account)
- [x] Best-guess location (Claude Haiku) on request when a photo has none, clearly marked as a guess

## 🎯 Milestone 1: Easier to share
- [ ] Apply for Unsplash **production** access (higher rate limit) once the app is ready to share
- [ ] A way for other people to install it without the Command Line Tools (a signed, notarized download)
- [ ] An app icon
- [ ] A friendly first-run screen for adding an access key, replacing the hidden Settings field

## 🖼️ Milestone 2: The slideshow
- [x] Pause and resume (Space bar), with a Paused / Resuming badge
- [x] Double-click a photo to favorite it, with an Instagram-style heart
- [x] Favorite a photo (♥) and a "Favorites only" slideshow
- [ ] Arrow keys on every display at once, not only the one in front
- [ ] Optional clock or date in a corner

## 🌙 Milestone 3: A real screen saver
- [ ] Revisit the `.saver` version in `saver-legacy/` so it can be picked in System Settings → Screen Saver, streaming from Unsplash like the app

## ↔️ Parity: Mac app and website
The same section is kept in both repos' `ROADMAP.md` (`bearhenson/nature-frames` and `bearhenson/nature-frames-web`). Update both when a gap closes.

**Shared already:** the same 21 categories (Unsplash's featured topics plus a few extras and NASA), mixed in a shuffled turn; the same transitions, filters and time-on-photo steps; credit with photographer, photo, category and Google Maps links; ← → through the last 12 photos; Space or an on-screen button to pause; ♥ Favorites (double-click, ♥ button or L; a Favorites category); download with a Markdown credits note; an optional clock; an offline fallback of the last 100 photos.

**Different on purpose:**
- Mac only: starts when the Mac is idle, "Play for" hand-over to the screen saver, one photo per display, best-guess locations (they spend the owner's Anthropic credit, so never on the public site), and your own search categories (on the website each visitor's searches would need their own Unsplash requests).
- Web only: touch gestures, Home Screen app, full screen with F, keep-the-screen-awake timer.
- Favorites are kept per device (the Mac app, and each browser), not synced.
- The Mac reads Unsplash's featured topics live (refreshed weekly); the website's list is fixed in `scripts/build-catalogue.mjs`. They match today; if Unsplash changes its featured topics, update the website's list to match.

**Gaps to close:**
- [ ] Unsplash production access: both share one demo key (50 requests an hour), and the website's builder spends about 21 of them every 3 hours. Only the owner can apply, on the Unsplash developer dashboard.
- [ ] Clock or date overlay (Mac: nature-frames#6, web: nature-frames-web#3)
- [ ] Mac: an on-screen Pause / Play button, like the website's (nature-frames#4)
- [ ] Mac: pan wide photos on portrait displays, like the website (nature-frames#5)
- [x] Custom search term as a category: Mac (nature-frames#7); not on the website, see above
- [x] Same category list (they match; see above)

## 💡 Ideas parking lot
- Photo of the day as the desktop wallpaper
- Seasonal categories (autumn leaves in October, snow in December)
- Search for any word as a category ("lighthouses", "foxes")
