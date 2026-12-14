# Roadmap

Pick something, open a GitHub Issue for it, and build it with Claude.

## ✅ Milestone 0: Slideshow app (done)
- [x] Full-screen slideshow on every display, streamed from Unsplash (only a small cache on the Mac)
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
- [x] Smarter guesses: weigh the photographer's home, description, tags and related photos with the image, and show a confidence level
- [x] Your own categories: any word, searched on Unsplash
- [x] On-screen Pause / Play button
- [x] Wide photos pan across portrait displays
- [x] Smart drift toward the photo's subject (Apple Vision, on the Mac)
- [x] Where in the world: a small satellite map and the local time there
- [x] One photo across every display, as a panorama
- [x] Export and import Favorites, to move them to the website or another Mac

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
- [x] A menu-bar button (⛰) with Start Slideshow and Settings
- [x] Previous and next buttons (‹ ›) on screen with the other controls
- [x] Click the photo to fade the controls away
- [x] Remove categories you don't use from the list in Settings (Edit list), remembered
- [x] Optional clock or date in a corner
- [x] "Not for me" (👎): hide a photo or a photographer for good, with "Show them again" in Settings

## 🌙 Milestone 3: A real screen saver
- [ ] Revisit the `.saver` version in `saver-legacy/` so it can be picked in System Settings → Screen Saver, streaming from Unsplash like the app

## 🌍 Feature ideas: what people love about photos, screen savers and our planet
The same list is kept in both repos' `ROADMAP.md`. Ranked roughly by how much joy each adds for the effort. **Both**, **Mac** or **Web** says where it fits. Every idea keeps to the house rules: no per-photo or per-visitor Unsplash requests (the demo key allows 50 an hour, shared by both apps) and no paid APIs called from the public site.

**Wonder: learning about the place**
- [ ] **"Where in the world" card** (Both; Mac done: nature-frames#9; Web to do): a small map pin or globe showing where the photo was taken, with the country and the local time there. Uses the location Unsplash already sends; no extra requests.
- [ ] **A sentence about the place** (Both): a short note from Wikipedia about the national park, mountain or city in the photo, on request. Wikipedia's API is free and needs no key.
- [ ] **Your travels this week** (Both): a gentle tally kept on the device ("this week you visited 23 countries and 4 oceans") with a map of the places seen. Nothing leaves the device.

**Calm: the screen-saver feeling**
- [ ] **Nature sounds** (Both; Mac done as part of Zen mode): optional, quiet rain or waves, off by default. The Mac makes them as it plays (no recordings to license). Next: forest birds and wind; the website.
- [ ] **Zen mode** (Both; Mac done: nature-frames#16; Web to do): calming photos (water, greenery, wide views), a slower pace and calming sound, chosen from [research on what soothes people](docs/zen-mode-research.md).
- [ ] **Time of day and seasons** (Both; Web in progress: nature-frames-web#5): sunrise photos in the morning, starry skies and the Moon at night, autumn leaves in October and snow in December. Built from search words the apps already use, so no extra requests.
- [ ] **Night mode** (Both; Web in progress: nature-frames-web#4): after a chosen hour, dim the photos and pick darker scenes, for a bedside photo frame or an iPad on the kitchen counter.
- [ ] **Weather in the corner** (Both; Mac done): the temperature and sky now at a place you choose, above the clock, from Open-Meteo (free, no key). Next: the weather *at the photo's location* in the "where in the world" line.
- [ ] **Sleep schedule** (Both; Mac done): a black screen and no photo requests between chosen hours, then photos again in the morning, like Aura and Meural frames. Space shows photos anyway.
- [x] **Smart drift** (Mac; done: nature-frames#8): drift and zoom toward the subject (the bird, the peak) using Apple's on-device Vision, instead of a random point.

**Beauty: better ways to see the photos**
- [ ] **Colour moods** (Both): pick a mood such as "blues and greens" or "golden hour", using the colour Unsplash sends with each photo, from photos already fetched.
- [ ] **Unsplash collections as categories** (Both): curated sets such as "Earth from above" or "National parks". One request per 30 photos, like the categories today.
- [x] **One panorama across every display** (Mac; done: nature-frames#10): a wide photo spread across two or three screens side by side.
- [ ] **Photographer spotlight** (Both): now and then, a run of photos from one photographer, with a short "about the photographer" credit, to honour the people behind the photos.

**Sharing and keeping**
- [ ] **Favorites between the Mac and the web** (Both; Mac done: nature-frames#11; Web in progress: nature-frames-web#6): export your Favorites as a file or a link, and import them on the other version. No account needed.
- [ ] **Photo of the day as the desktop wallpaper** (Mac), and as a share card (Web).
- [ ] **Describe the photo** (Both): read Unsplash's own short description of the photo aloud with VoiceOver, and show it on request, for accessibility.

**Our planet**
- [ ] **Earth today** (Both): NASA's daily full-disc photo of Earth from space (the EPIC camera) as a category. NASA's API is free; the website's builder would fetch it once a day.
- [ ] **Protect what you see** (Both): an optional link under a national park or reserve photo to the group that looks after it. No tracking and no ads.

## ↔️ Parity: Mac app and website
The same section is kept in both repos' `ROADMAP.md` (`bearhenson/nature-frames` and `bearhenson/nature-frames-web`). Update both when a gap closes.

**Shared already:** the same 21 categories (Unsplash's featured topics plus a few extras and NASA), mixed in a shuffled turn; the same transitions, filters and time-on-photo steps; credit with photographer, photo, category and Google Maps links; ← → through the last 12 photos; Space or an on-screen button to pause; ♥ Favorites (double-click, ♥ button or L; a Favorites category); download with a Markdown credits note; an optional clock; an offline fallback of the last 100 photos.

**Different on purpose:**
- Mac only: starts when the Mac is idle, a menu-bar button to start it, "Play for" hand-over to the screen saver, one photo per display or one panorama across them all, smart drift (Apple Vision), best-guess locations (they spend the owner's Anthropic credit, so never on the public site), and your own search categories (on the website each visitor's searches would need their own Unsplash requests).
- Web only: touch gestures, Home Screen app, full screen with F, keep-the-screen-awake timer.
- Favorites are kept per device (the Mac app, and each browser), not synced; export a file on one and import it on the other to move them.
- The Mac reads Unsplash's featured topics live (refreshed weekly); the website's list is fixed in `scripts/build-catalogue.mjs`. They match today; if Unsplash changes its featured topics, update the website's list to match.

**Gaps to close:**
- [ ] Unsplash production access: both share one demo key (50 requests an hour), and the website's builder spends about 21 of them every 3 hours. Only the owner can apply, on the Unsplash developer dashboard.
- [ ] Clock or date overlay (Mac done: nature-frames#6; web in progress: nature-frames-web#3)
- [ ] Zen mode: calming photos, a slower pace and calming sound (Mac done: nature-frames#16; web to do)
- [ ] Weather in the corner, from Open-Meteo (Mac done; web to do)
- [ ] Sleep overnight: a black screen between chosen hours (Mac done; the website's Night mode, nature-frames-web#4, dims instead)
- [ ] "Not for me" (👎): hide a photo or a photographer (Mac done; web to do)
- [x] Mac: an on-screen Pause / Play button, like the website's (nature-frames#4)
- [x] Mac: pan wide photos on portrait displays, like the website (nature-frames#5)
- [x] Custom search term as a category: Mac (nature-frames#7); not on the website, see above
- [x] Same category list (they match; see above)

## 💡 Ideas parking lot
- ~~Search for any word as a category ("lighthouses", "foxes")~~ Done on the Mac (Your own categories)
