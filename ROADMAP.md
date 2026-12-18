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
- [x] ← history of the last 100 photos, kept between launches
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
- [x] Save button: the full-size photo plus a Markdown note of credits and links, in Downloads › Pale Blue
- [x] Two NASA categories: NASA (NASA sites), NASA's own imagery from NASA's APIs (Astronomy Picture of the Day, EPIC's whole Earth, the NASA Image Library), which can't be removed from the list; and NASA (Unsplash), NASA's Unsplash account
- [x] Best-guess location (Claude Haiku) on request when a photo has none, clearly marked as a guess
- [x] Smarter guesses: weigh the photographer's home, description, tags and related photos with the image, and show a confidence level
- [x] Your own categories: any word, searched on Unsplash
- [x] On-screen Pause / Play button
- [x] Like the website (December 2026): a countdown ring on Pause, ‹ › beside Pause, Zen sound outside Zen mode, Settings in four tabs with folded categories
- [x] Wide photos pan across portrait displays
- [x] Smart drift toward the photo's subject (Apple Vision, on the Mac)
- [x] Where in the world: a small satellite map and the local time there
- [x] One photo across every display, as a panorama
- [x] Export and import Favorites, to move them to the website or another Mac

## 🎯 Milestone 1: Easier to share
- [ ] Apply for Unsplash **production** access (higher rate limit) once the app is ready to share
- [ ] A way for other people to install it without the Command Line Tools (a signed, notarized download)
- [x] An app icon (the Pale Blue mark, see BRAND.md)
- [ ] A friendly first-run screen for adding an access key, replacing the hidden Settings field

## 🖼️ Milestone 2: The slideshow
- [x] Pause and resume (Space bar), with a Paused / Resuming badge
- [x] Double-click a photo to favorite it, with an Instagram-style heart
- [x] Favorite a photo (♥) and a "Favorites only" slideshow
- [ ] Arrow keys on every display at once, not only the one in front
- [x] A menu-bar button (⛰) with Start Slideshow and Settings
- [x] Previous and next buttons (‹ ›) on screen with the other controls
- [x] Click the photo to fade the controls away
- [x] Play / Pause in the middle of the screen, like a video player
- [x] Click the weather to open Apple's Weather app at that place
- [x] Remove categories you don't use from the list in Settings (Edit list), remembered
- [x] Optional clock or date in a corner
- [x] "Not for me" (👎): hide a photo or a photographer for good, with "Show them again" in Settings

## 🌙 Milestone 3: A real screen saver
- [ ] Revisit the `.saver` version in `saver-legacy/` so it can be picked in System Settings → Screen Saver, streaming from Unsplash like the app

## 🌍 Feature ideas: what people love about photos, screen savers and our planet
The same list is kept in both repos' `ROADMAP.md`. Ranked roughly by how much joy each adds for the effort. **Both**, **Mac** or **Web** says where it fits. Every idea keeps to the house rules: no per-photo or per-visitor Unsplash requests (the demo key allows 50 an hour, shared by both apps) and no paid APIs called from the public site.

**Wonder: learning about the place**
- [x] **"Where in the world" card** (Both; Mac: pale-blue#9; Web: a street map and the local time there): a small map pin or globe showing where the photo was taken, with the country and the local time there. Uses the location Unsplash already sends; no extra requests.
- [ ] **A sentence about the place** (Both): a short note from Wikipedia about the national park, mountain or city in the photo, on request. Wikipedia's API is free and needs no key.
- [ ] **Your travels this week** (Both): a gentle tally kept on the device ("this week you visited 23 countries and 4 oceans") with a map of the places seen. Nothing leaves the device.

**Calm: the screen-saver feeling**
- [x] **Nature sounds** (Both): done as Zen mode's sound (ocean waves, gentle rain, soft tones), generated as it plays rather than recorded loops, plus birdsong over a breeze and lo-fi beats (also generated).
- [x] **Your own music** (Mac): a Spotify playlist during the slideshow, another for Zen mode, with shuffle, played in the Spotify app on the Mac so free accounts work (no Spotify Web API).
- [x] **Zen mode** (Both; Mac: pale-blue#16; Web: pale-blue-web#7): calming photos (water, greenery, wide views), a slower pace and calming sound, chosen from [research on what soothes people](docs/zen-mode-research.md).
- [ ] **Time of day and seasons** (Both; Web done: pale-blue-web#5; Mac to do): sunrise photos in the morning, starry skies and the Moon at night, autumn leaves in October and snow in December. Built from search words the apps already use, so no extra requests.
- [ ] **Night mode** (Both; Web done: pale-blue-web#4; Mac has "Sleep overnight" instead, to do): after a chosen hour, dim the photos and pick darker scenes, for a bedside photo frame or an iPad on the kitchen counter.
- [x] **Weather in the corner** (Both; Mac and Web done): the temperature and sky now at a place you choose, above the clock, from Open-Meteo (free, no key). Next: the weather *at the photo's location* in the "where in the world" line.
- [x] **Sleep schedule** (Both; Mac and Web done): a black screen and no photo requests between chosen hours, then photos again in the morning, like Aura and Meural frames. Space shows photos anyway.
- [x] **Smart drift** (Mac; done: pale-blue#8): drift and zoom toward the subject (the bird, the peak) using Apple's on-device Vision, instead of a random point.

**Beauty: better ways to see the photos**
- [ ] **Colour moods** (Both): pick a mood such as "blues and greens" or "golden hour", using the colour Unsplash sends with each photo, from photos already fetched.
- [ ] **Unsplash collections as categories** (Both): curated sets such as "Earth from above" or "National parks". One request per 30 photos, like the categories today.
- [x] **One panorama across every display** (Mac; done: pale-blue#10): a wide photo spread across two or three screens side by side.
- [ ] **Photographer spotlight** (Both): now and then, a run of photos from one photographer, with a short "about the photographer" credit, to honour the people behind the photos.

**Sharing and keeping**
- [ ] **Favorites between the Mac and the web** (Both; Mac done: pale-blue#11; Web in progress: pale-blue-web#6): export your Favorites as a file or a link, and import them on the other version. No account needed.
- [ ] **Photo of the day as the desktop wallpaper** (Mac), and as a share card (Web).
- [ ] **Describe the photo** (Both): read Unsplash's own short description of the photo aloud with VoiceOver, and show it on request, for accessibility.

**Our planet**
- [ ] **Earth today** (Both; Mac done, in the NASA category): NASA's daily full-disc photo of Earth from space (the EPIC camera) as a category. NASA's API is free; the website's builder would fetch it once a day.
- [ ] **Protect what you see** (Both): an optional link under a national park or reserve photo to the group that looks after it. No tracking and no ads.

## 🔭 Ideas: more photo sources
The same list is kept in both repos' `ROADMAP.md`. Free, openly licensed collections of photos of our planet and the universe that could join Unsplash as new categories. NASA (the Astronomy Picture of the Day, EPIC's daily Earth and the NASA Image Library) is already being added, so it isn't repeated here. Researched December 2026; check each source's terms again before building. The same house rules apply: no per-visitor requests from the public site (the website's builder fetches a catalogue on a schedule), no paid APIs, and every photo shows its credit and licence.

**Best fits (try these first)**
- [ ] **ESA/Webb and ESA/Hubble** (Both): the most breathtaking space photos there are, galaxies, nebulae and star nurseries from the James Webb and Hubble telescopes, in sizes up to wallpaper and full resolution. Licence: CC BY 4.0, free to use with the credit "ESA/Webb" or "ESA/Hubble" (plus any names given) shown clearly and linked. No key needed; each site publishes its whole image list as one JSON file (`esahubble.org/images/json/`, and the same on `esawebb.org`), so the builder can fetch it once a day. Skip logos, and mark the "artist's impression" pictures so they aren't mistaken for photos.
- [ ] **ESO, the European Southern Observatory** (Both): the night sky from the Chilean desert, the Milky Way over giant telescopes, auroras, nebulae. Licence: CC BY 4.0, credit "ESO" (plus names given). Same kind of image list as ESA/Hubble, so the same code would work for all three.
- [ ] **Wikimedia Commons Picture of the Day** (Both): one hand-picked, top-quality photo a day, often landscapes, wildlife and the sky, chosen by Commons volunteers. Licences vary by photo (mostly CC BY, CC BY-SA or public domain), and the API returns the licence and author for each, which we would show. No key; Wikimedia's free "featured content" feed (`/feed/v1/wikipedia/en/featured/YYYY/MM/DD`) has the day's picture, and Commons' "Featured pictures" (a few thousand of the very best) could fill a whole category. Ask nicely: send a User-Agent that names the app.
- [ ] **NASA Earth Observatory, Image of the Day** (Both): a daily satellite view of Earth with a short story (volcano plumes, blooming lakes, dust storms, city lights). It moved to `science.nasa.gov/earth/earth-observatory/` in late 2025 and goes on daily, with a large archive. Generally free to use with credit to NASA Earth Observatory (as NASA's own photos are), but has no API or feed now, so the builder would read the page; best tried once the NASA work in progress is done.
- [ ] **NOAA GOES live Earth** (Both): the whole Earth, or North America, as the weather satellite sees it right now, refreshed every few minutes. US government, public domain (credit NOAA / NESDIS). No key; plain image links on NOAA's site. A natural "Earth right now" companion to EPIC.

**Good fits, with some work**
- [ ] **Pixabay** (Mac first): millions of nature photos, very like Unsplash. Free licence, no credit required but asked for ("from Pixabay"). Free key; 100 requests a minute (far more than Unsplash's 50 an hour). But its rules say not to link to its images permanently: the Mac app already keeps a local cache, which fits; the website would have to copy photos to its own host, so it is Mac first. Normal keys give photos up to 1,280 pixels wide, a little small for a big screen, and full HD needs Pixabay's approval.
- [ ] **US National Park Service** (Both): photos of every national park. Free key from `nps.gov/subjects/developer`; the parks list returns photos with a title, caption and credit. Most are public domain (taken by park staff), but some are not, so we'd keep only the ones marked as NPS. Lovely to pair with "Protect what you see".
- [ ] **iNaturalist, research-grade wildlife** (Both): close-up photos of birds, insects, flowers and fungi, identified by experts, with the species name and where it was seen (a lovely "Wonder" card). No key; asks for no more than 60 requests a minute. Photographers pick their own licence, so we'd ask only for CC0 and CC BY photos (not "non-commercial") and credit each one. Quality varies, so pick only "favourited" or top photos.
- [ ] **Openverse** (Both): a free search across hundreds of millions of openly licensed images (Flickr, Wikimedia and museums), from the WordPress project. It can filter to licences that allow any use, and it returns the credit text ready to show. Works without a key at low volume, free key for more. Good as a backup "custom search" source once Unsplash's limit is hit.
- [ ] **Copernicus Sentinel and ESA "Earth from Space"** (Both): Europe's satellites' colourful views of coasts, rivers, glaciers and farmland. ESA images are mostly CC BY-SA 3.0 IGO (credit "ESA" and "contains modified Copernicus Sentinel data"). No simple API, so the builder would pick from ESA's image galleries.

**Looked at, not a fit right now**
- **Pexels**: free and much loved, but it stopped issuing new API keys (its API page says "paused", December 2026). Revisit when it reopens.
- **Smithsonian Open Access**: millions of public-domain (CC0) images through a free api.data.gov key, but mostly museum objects and specimens, few big scenic photos. Maybe a "Treasures" category later.
- **Flickr Commons**: mostly historical archive photos with "no known copyright restrictions"; its API needs a key and is for non-commercial use. Better reached through Openverse.
- **USGS Landsat "Earth as Art"**: stunning, public domain, but a fixed set of a few hundred pictures with no API; could be a small hand-made category.
- **JAXA**: beautiful, but not openly licensed: its terms ask for permission for some uses, which doesn't suit a public app.

## ↔️ Parity: Mac app and website
The same section is kept in both repos' `ROADMAP.md` (`bearhenson/pale-blue` and `bearhenson/pale-blue-web`). Update both when a gap closes.

**Shared already:** the same 21 categories (Unsplash's featured topics plus a few extras and NASA), mixed in a shuffled turn; the same transitions, filters and time-on-photo steps; credit with photographer, photo, category and Google Maps links; where in the world (a small map and the local time there); ← → and ‹ › through earlier photos; Space or an on-screen button to pause; click the photo to fade the controls; ♥ Favorites (double-click, ♥ button or L; a Favorites category) with Export and Import between them; 👎 Not for me (hide a photo or a photographer) with Show them again; Edit list to take categories off; Zen mode (the same six calming searches, 30-second minimum, 4-second cross-fade, and the same generated ocean, rain and soft-tone sounds); weather from Open-Meteo with °F / °C by clicking; sleep overnight; a clock; download with a Markdown credits note; an offline fallback of the last 100 photos.

**Different on purpose:**
- Mac only, because a web page can't: starts when the Mac is idle, "Play for" hand-over to the screen saver, the menu-bar button, one photo per display or one panorama across them, and smart drift toward the subject (Apple's Vision on the Mac). The Mac's map is Apple's satellite map; the web's is OpenStreetMap.
- Mac only, because of cost on a public site: best-guess locations (they spend the owner's Anthropic credit).
- Web only: touch gestures, Home Screen app, full screen with F, keep-the-screen-awake timer, Night mode, and "Right now" (time of day and season).
- Going back with ←: the Mac remembers the last 100 photos, even after the app closes; the website keeps the last 12 of the current visit.
- Favorites and hidden photos are kept per device (the Mac app, and each browser), not synced; Favorites move with Export and Import.
- The Mac reads Unsplash's featured topics live (refreshed weekly); the website's list is fixed in `scripts/build-catalogue.mjs`. They match today; if Unsplash changes its featured topics, update the website's list to match.

**Gaps to close:**
- [ ] Unsplash production access: both share one demo key (50 requests an hour), and the website's builder spends about 25 of them every 3 hours. Only the owner can apply, on the Unsplash developer dashboard.
- [x] Clock or date overlay (Mac: pale-blue#6, web: pale-blue-web#3)
- [x] Web: Zen mode, weather, sleep overnight, 👎 Not for me, Edit list, click to fade, ‹ › buttons, where in the world (December 2026)
- [ ] Mac: Night mode and "Right now" (time of day and season), like the website
- [x] Mac: an on-screen Pause / Play button, like the website's (pale-blue#4)
- [x] Mac: pan wide photos on portrait displays, like the website (pale-blue#5)
- [x] Custom search term as a category: Mac (pale-blue#7); website through a small Cloudflare Worker that searches Unsplash with the key, keeps each word's photos for 6 hours, and stops while fewer than 30 requests are left in the hour
- [x] Same category list (they match; see above)

## 💡 Ideas parking lot
- ~~Search for any word as a category ("lighthouses", "foxes")~~ Done on the Mac (Your own categories)
