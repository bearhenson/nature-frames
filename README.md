![Pale Blue logo: a pale blue dot in a band of sunlight](https://raw.githubusercontent.com/bearhenson/pale-blue/main/brand/pale-blue-mark.png)

# Pale Blue

*The whole world, slowly.* Pale Blue was called **Nature Frames** until December 2026; the website is [Pale Blue · Web](https://github.com/bearhenson/pale-blue-web). The logo and how to use it: [BRAND.md](BRAND.md).

A full-screen photo slideshow for the Mac that streams beautiful photos from [Unsplash](https://unsplash.com/?utm_source=nature_frames&utm_medium=referral). It starts by itself when your Mac sits idle, keeps each photo front and center, and lets you jump to the photographer's work on Unsplash when something inspires you. Tick **[Zen mode](#zen-mode)** for calming photos at a slower pace, with soothing sound. Play your own **[Spotify playlist](#music-from-spotify)** with it if you like, even with a free account.

Photos come fresh from Unsplash. If Unsplash can't be reached, or its hourly request limit has been used up, the slideshow keeps going with photos from a **small cache on your Mac** (see [Offline and over the limit](#offline-and-over-the-limit)).

---

## Features

### The slideshow
- **Full-screen photos on every display**, each screen showing a different photo, or **one photo spread across all of them** as a panorama (Settings › Several displays). In panorama mode the main display picks the photos and shows the credit, ← → and Space work from any screen, and Slide and Push become a cross-fade so the photo stays lined up at the seams.
- **A slow drift** on each photo, and a **transition** of your choice between them. The drift is **smart**: it zooms in gently on the photo's subject (the bird, the peak, the lighthouse), found on the Mac by Apple's Vision, so nothing is sent anywhere. When nothing stands out, it drifts toward a random point as before.
- **Portrait displays:** on a screen turned on its side, wide photos show at full height and **pan slowly across** instead, so you see the whole scene.
- **The photo comes first.** The title and photographer credit show for about 3 seconds, then fade away.
- **Where it was taken.** When the photographer added a location (about two photos in three), it shows under the credit with a 📍 pin. Click it to open the spot in **Google Maps**.
- **Where in the world.** When the photo has a place name from the photographer, a small **satellite map** with a pin sits beside the place name, and a line underneath gives the **local time there**, such as "6:40 AM there · 9 hours ahead". Many photos come with a place name but no map position; the Mac then finds the place by name with Apple's geocoder. Click the map to open Google Maps. The map comes from Apple Maps and the time from the Mac's own time-zone table, checked with Apple's geocoder now and then; neither uses Unsplash requests.
- **Start it any time from the menu bar.** A small Pale Blue button (the logo's ring and dot) sits in the Mac's menu bar. Its menu has **Start Slideshow**, **Settings…** (starts the slideshow with Settings open), a line saying when it will start by itself, and **Hide This Button**. A start from the menu bar shows photos even during the sleep hours. To bring a hidden button back, tick it in Settings.
- **Starts when the Mac is idle**, after the time you choose in Settings (1½ minutes at first). It stays out of the way when the screen is locked or asleep, when the Mac's own screen saver is running, or while a video is playing.
- **Weather in the corner**, if you like (Settings › Weather, off at first): choose Temperature or Temperature and sky, type your town or city, and the weather now (such as "☁️ 48°F Drizzle") shows in the bottom-right corner of every display, just above the clock. Hover over it to see which place it's for. **Click it to open Apple's Weather app** at that place, for the hourly and 10-day forecast; the slideshow closes, as it does for an Unsplash link. The weather comes from [Open-Meteo](https://open-meteo.com/), which is free and needs no key or account, so it never touches the Unsplash limit; it's checked every 15 minutes, as often as Open-Meteo updates it (and kept between starts), and not at all while the slideshow sleeps. Apple's Weather app uses Apple's own forecasts, so the two can differ by a degree or two. Only the place you typed is sent, to find it on the map.
- **The date, time and weather can fade away**, if you like (Settings › Screen › Fade the date, time and weather, off at first): tick **Fade away after** and type how many seconds, such as 10. They show with each new photo, and whenever you move the mouse, then fade slowly so the photo fills the screen. Untick it to keep them on.
- **Sleeps overnight**, if you like (Settings › Sleep overnight, off at first): between the times you choose, such as 10:00 PM to 7:00 AM, the photo fades to black, the controls and clock go away, and no photos load, so no Unsplash requests are used. In the morning a fresh photo fades in by itself. It doesn't start when the Mac is idle during those hours either. Move the mouse to see when it wakes; press **Space** to show photos anyway until the morning, or Esc to exit. The display stays on (black) so the photos can come back; to let the Mac turn the display off overnight instead, choose a **Play for** time rather than "Until I press Esc".
- **Plays for as long as you choose** (10 minutes at first), then hands over to the Mac's own screen saver, or display sleep if no screen saver is set, and closes when it does. Or keep it playing until you press Esc.

### Zen mode
- **A calmer slideshow, chosen from the research on what soothes people** (Settings › Zen mode, off at first). Tick it and the slideshow switches straight away to:
  - **Calming photos**: calm lakes, misty forests, ocean shores, waterfalls, green meadows and mountain valleys. Scenes with water, greenery and wide views are the ones studies find most restful. Photos that are very dark or a loud red or magenta on average are skipped, using the colour Unsplash already sends, so it costs nothing extra. These six take the place of your chosen categories while Zen mode is on (one Unsplash request per 30 photos, as usual).
  - **A slower pace**: each photo stays at least 30 seconds, always with a slow 4-second cross-fade and a gentler drift.
  - **Calming sound**, if you like (it can also play outside Zen mode: tick **Play it outside Zen mode too**): **Ocean waves** (at first), **Gentle rain**, **Birdsong**, **Soft tones** or **Lo-fi beats**, or **No sound**, with a volume slider. The waves roll in about six times a minute, the pace of slow, calming breathing, and the soft tones are a few slow notes over a low drone that swells and fades at that same pace. Birdsong is birds calling every few seconds, near and far, left and right (chirps, short whistled phrases and trills), over a soft breeze in the leaves. Lo-fi beats is a slow, lazy beat (72 a minute) with warm electric-piano chords, a round bass, tape wobble and a little vinyl crackle, all composed by the app. The sound fades in gently, fades out when the slideshow ends, and stays quiet during the sleep hours.
- **The sound is made on your Mac as it plays**, so there are no recordings or music to license, and nothing is downloaded or streamed. It plays once however many displays there are.
- **Why these choices?** The research behind each one, in plain language with sources, is in [Zen mode: what the research says calms us](docs/zen-mode-research.md).

### Music from Spotify
- **Your own Spotify playlist plays with the slideshow**, if you like: tick **Play music from Spotify** in Settings (off at first) to turn the music on, and untick it to turn it off. Ticking it shows the boxes for the links, which are kept while it's off. Paste a playlist link into **Playlist** (in Spotify, click **•••** on the playlist › **Share** › **Copy link to playlist**). Album links work too.
- **A separate playlist for Zen mode.** The **Zen mode** box is played instead while Zen mode is on, and ticking or unticking Zen mode switches between the two straight away. Leave either box empty for no music then. To hear only your playlist in Zen mode, set Zen mode's **Sound** to **No sound**.
- **Shuffle** (on at first) plays the songs in random order; untick it to play the playlist in order.
- **It uses the Spotify app on your Mac**, so it works with a **free Spotify account** and there's nothing to sign in to here. If Spotify isn't open, it opens in the background. The first time, macOS asks to let Pale Blue control Spotify: click **OK** (the slideshow steps back so you can see the question). To change your answer later: System Settings › Privacy & Security › Automation › Pale Blue.
- **It doesn't interrupt your music.** If Spotify is already playing when the slideshow starts, it keeps playing what you chose (pasting a link in Settings switches it). When the slideshow ends, it pauses only the music it started. It also pauses during the sleep hours.
- Spotify free accounts play ads now and then, as they always do. Nothing about your Spotify account or listening is read or sent anywhere.

### Offline and over the limit
- **There's always something to see.** Pale Blue keeps a cache of the **last 100 photos it showed**. When Unsplash can't be reached (no internet, Unsplash is down) or the **hourly request limit** has been used up, the slideshow plays photos from this cache instead of a blank screen.
- Cached photos from your chosen categories play first, and each one keeps its credit, location and links.
- As soon as Unsplash is available again, fresh photos take over by themselves.
- The cache fills as you watch, so a brand-new install has nothing to fall back on until it has shown some photos.
- It takes about 150 to 250 MB, in `~/Library/Caches/Pale Blue`. The same copies serve going back with ←. The oldest photos drop out as new ones are added, macOS may clear it if disk space runs low, and `./uninstall.sh` removes it.

### Keyboard and mouse
- **L** adds the photo on screen to Favorites, or removes it.
- **← and →** go to the previous and next photo. The **last 100 photos** are kept for going back, **even after the app closes**: open Pale Blue again and ← steps back through the photos from last time (on the main display, when there are several), with their credit and links. Going back reads the photos from the cache on the Mac, so it costs no Unsplash requests and works offline.
- **The ‹ and › buttons**, either side of the Pause button in the middle of the screen, do the same with a click. They show with the other controls, and ‹ is dimmed when there's no earlier photo to go back to.
- **Space** pauses the slideshow: the photo stays and holds still, and a **Paused** badge shows in the middle of the screen, then a small "Paused · Space to resume" pill stays in the top-left corner. Press Space again and a **Resuming** badge shows as the slideshow carries on. ← and → still browse while paused.
- **The Pause button** (❚❚) sits in the **middle of the screen**, like a video player's, and shows and fades with the other controls. It does the same as Space, and turns into ▶ Play while paused. **While the slideshow plays, a thin ring around it fills up** until the next photo, so it's plain the slideshow is moving on; the ring goes away while paused.
- **Double-click** the photo to add it to Favorites, with a big heart that pops up in the middle, as on Instagram.
- **Esc** is the only key that ends the slideshow. A hint in the top-right corner says so when the slideshow starts and whenever the controls are showing.
- **The ✕ button** in the top-left corner, where a Mac window's close button sits, closes Pale Blue too. It shows and fades with the other controls, and looks like the other round buttons.
- **Click the photo** to hide the controls: the credit, links and buttons fade gently away (a little faster than when they fade on their own), so you can look at the photo. A small nudge of the mouse right after doesn't bring them straight back; a real move or another click does. Clicks on a button or link still do what they say.
- **Move the mouse** (or click, or press another key) to bring back the credit, the buttons and the links:
  - **More by the photographer** opens their Unsplash profile.
  - **This photo & related images** opens the photo's Unsplash page.
  - **More of this category** opens the Unsplash topic, such as Nature or Animals.
  Clicking a link opens it in your default browser and closes the slideshow.

### Not for me (👎)
- **The 👎 button** (below the ♥ button) is the opposite of ♥. Click it and two choices appear beside it: **Hide this photo**, or **Hide all by** the photographer. Pick one and the slideshow moves straight on to the next photo, on every display.
- Hidden photos and photographers never come back: not from Unsplash, not from the offline cache, not from Favorites (hiding a favorite also takes it out of Favorites), and not when going back with ←.
- Only the photo's ID or the photographer's Unsplash username is kept, in the app's preferences on your Mac. It costs no Unsplash requests.
- Changed your mind? Settings shows how many photos and photographers are hidden (hover to see the names), with a **Show them again** button.

### Best-guess locations
- About 4 in 10 Unsplash photos come with no location. For those, the credit offers **"Guess where this was taken"**. Click it and Pale Blue asks Claude (Anthropic's AI, using the small, fast Haiku model) to work out where it was taken.
- **It weighs several clues, not just the picture.** Besides the photo itself, Claude gets its title and description, its tags and collections, where the photographer says they're based, and up to 12 related photos on Unsplash (their titles, descriptions and photographers, marking any by the same photographer). A landmark it recognises or the photographer's own words count most; where the photographer lives counts least, since people travel.
- **Only when you click.** Nothing is ever sent to Anthropic automatically, so you decide what your API key spends. Each click also makes 2 Unsplash requests for the clues (skipped when fewer than 10 are left this hour, so the slideshow keeps enough). While it looks, the line reads "Looking at the photo and its clues…".
- A guess is marked clearly, with how sure it is: **"? Best guess: probably Moraine Lake, Canada · fairly sure"**, "possibly … · some clues agree" or "perhaps … · a loose guess", with a question-mark icon instead of the map pin. The less sure it is, the less specific the place (a loose guess may name only a country). It still opens Google Maps, and hovering over it lists the clues Claude relied on. Saved notes include the confidence and clues too.
- With nothing to go on (close-ups, skies, the Moon), the line reads "not enough clues to guess".
- Each answer is kept, so a photo is never paid for twice, and browsing back costs nothing. If a lookup fails (offline or busy), you can click to try again.
- It needs an Anthropic API key: add `ANTHROPIC_API_KEY=...` to the project's `.env` file (see `.env.example`); you can get a key at console.anthropic.com. Each guess costs a fraction of a cent. Without a key, the link doesn't appear and everything else works as before.

### Saving a photo
- **The save button** (⤓, just below the ⚙︎ gear) appears with the other controls when the mouse moves. One click saves the photo on screen to **Downloads › Pale Blue**, and the slideshow keeps playing.
- Each save is the **full-size image** plus a **Markdown note** with the same name. The note has the photo's title, the Unsplash credit ("Photo by … on Unsplash"), and links to the photo and related images, the photographer's work, more photos in the same category, and where it was taken (Google Maps). It also links the Unsplash License.
- The photo is saved as Unsplash sent it, without the slideshow's filter.
- Saving lets Unsplash know about the download, as their guidelines ask, which credits the photographer.
- The first time, macOS may ask whether Pale Blue can use your Downloads folder. The slideshow steps aside so you can answer.

### Favorites (♥)
- **The heart button** (♥, below the save button) adds the photo on screen to your **Favorites**, and fills in red. Click it again to remove the photo. Pressing **L** does the same.
- **Double-click the photo** to favorite it the quick way: a big white heart springs up in the middle of the screen and fades away. A double-click only adds; to remove a favorite, use the ♥ button or L.
- In Settings, **♥ Favorites** is the first category, with how many photos you've added. Tick it alone for a **Favorites-only slideshow**, or with other categories to mix your favorites in. With no favorites yet, it shows other photos as if nothing were ticked.
- Favorite photos keep their credit, location and links, and the credit reads "♥ Favorites · Nature" (or whichever category the photo came from).
- Showing favorites costs no Unsplash API requests. Only each photo's details are kept (up to 1,000), in `~/Library/Application Support/Pale Blue/favorites.json`; the images still come from Unsplash. Offline, favorites with a copy in the cache still play.
- **Move Favorites between the Mac and the website.** In Settings, **Export ♥ Favorites** saves them to *Downloads › Pale Blue › Pale Blue Favorites.json*. On the website, Settings › **Import ♥ Favorites** takes that file, and the website's **Export** makes one the Mac takes with **Import ♥ Favorites…**. Importing adds only the photos you don't have yet, so it's safe to do again. It also works between two Macs.
- Otherwise the website keeps its own Favorites in each browser.

### Settings (the ⚙︎ gear, top right)
Settings has five tabs, as on the website: **Photos** (categories, time on each photo, transition, filter), **Zen & Sound** (Zen mode, its sound, Spotify), **Screen** (start automatically, play for, menu-bar button, clock, weather, fading them, sleep overnight, several displays), **Favorites** (export and import, hidden with 👎) and **About**: why Pale Blue exists (to stir wonder and awe at our planet, so you fall in love with it and go out and experience it fully), how the name comes from Carl Sagan's "pale blue dot" (Voyager 1's 1990 photo of Earth, a speck in a sunbeam), with his words, links to his Pale Blue Dot passage (The Planetary Society) and Voyager's photo (NASA), which open in the browser and end the slideshow like the credit's links, and the credits. Every tab keeps the same height, so the panel doesn't jump. The categories fold to one line that says what's chosen (such as "♥ Favorites, Nature and 2 more"); click it to open the list (Edit list opens it too).

- **Zen mode**: tick it for calming photos at a slower pace, then pick a **Sound** and its volume. Tick **Play it outside Zen mode too** to hear the sound with any categories. See [Zen mode](#zen-mode).
- **Play music from Spotify**: tick it to turn the music on (untick to turn it off), then paste a playlist link for the usual slideshow and another for Zen mode, and tick **Shuffle** for a random order. See [Music from Spotify](#music-from-spotify).
- **Time on each photo**: 10, 15 or 20 seconds, then every 30 seconds up to 5 minutes, every minute up to 10 minutes, and every 5 minutes up to 30 minutes. The slider snaps to each step, and the change applies right away.
- **Start automatically**: how long the Mac must be idle before the slideshow starts, from 1 minute to 1 hour, or **Never**. It applies right away, with no restart.
- **Play for**: how long the slideshow plays before the Mac's screen saver (or display sleep) takes over, from 5 minutes to 4 hours, or **Until I press Esc**. It counts from when the slideshow started and applies right away.
- **Menu-bar button**: tick or untick the Pale Blue button in the menu bar. It appears or goes within a few seconds.
- **Categories**: **♥ Favorites** (see [Favorites](#favorites-)), and any mix of Unsplash topics, such as Nature, Animals, Travel and Textures, plus two NASA boxes: **NASA (NASA sites)**, NASA's own imagery straight from NASA (see [NASA](#nasa)), and **NASA (Unsplash)**, the photos NASA posts on its Unsplash account (astronauts, planets, rocket launches). **Edit list** can remove any category except ♥ Favorites and NASA (NASA sites). Photos from all the chosen categories are mixed together from the first photo on, each category taking its turn in a shuffled order. The slideshow switches as soon as you tick a box. With none checked, any photo can show.
- **Your own categories**: type any word under the categories, such as *lighthouses* or *foxes*, and press **Add**. It's ticked straight away and mixes in like any other category, searched on Unsplash with the same one request per 30 photos. The last 8 you added stay in the list (with a 🔍) to tick or untick later. They're shown with capitals, like the other categories (*lighthouses* shows as Lighthouses), however you typed them.
- **Fewer categories to choose from**: click **Edit list** beside Categories, then the red ⊖ next to any category you never use. It leaves the list (and stops showing, if it was ticked), and stays gone the next time you open Settings. **Bring back … removed** puts the Unsplash categories back; your own searches can be added again by typing them. ♥ Favorites always stays. Click **Done editing** to tick boxes again.
- **Export ♥ Favorites / Import ♥ Favorites…**: move your Favorites to the website or another Mac. See [Favorites](#favorites-).
- **Hidden with 👎**: how many photos and photographers you've hidden (hover to see the names), with **Show them again**. See [Not for me](#not-for-me-).
- **Transition**: how one photo gives way to the next: **Cross-fade**, **Fade to Black**, **Slide** (the new photo slides in over the old one), **Push** (the new photo pushes the old one off the screen) or **Zoom** (the new photo settles in from slightly larger). Going back with ← makes Slide and Push come from the left. In Zen mode it's always a slow cross-fade.
- **Filter**: Original, Ansel Adams (dramatic black and white), Sepia, Moody, Faded Film and Vintage. It applies right away.
- **Clock**: **Off**, **Time**, or **Time and date**, shown small in the bottom-right corner of every display. It follows the Mac's 12- or 24-hour setting.
- **Weather**: **Off**, **Temperature** (such as "48°F"), or **Temperature and sky** (such as "48°F Drizzle"), above the clock on every display, like the Clock choice. Below it, type a town or city (add the state or country after a comma to pick between places with the same name, such as *Portland, Maine*) and press **Show**. Switching to Off keeps the place for next time. Beside it, **°F / °C** picks the unit (at first, whichever the Mac uses). See [The slideshow](#the-slideshow).
- **Fade the date, time and weather**: tick **Fade away after** and type the seconds (1 to 600, 10 at first) the clock and weather stay with each new photo before they fade. Typing a number ticks it. Unticked, they stay on.
- **Sleep overnight**: tick **Black screen from** and pick the times (10:00 PM to 7:00 AM at first). It applies right away. See [The slideshow](#the-slideshow).
- **Several displays** (only with more than one display): tick it to spread one photo across all of them as a panorama, from the next time the slideshow starts.
- Esc or Done closes Settings.

---

## NASA
The **NASA (NASA sites)** category shows NASA's own pictures, fetched from NASA rather than Unsplash, so it never uses Unsplash's hourly requests:
- **Astronomy Picture of the Day**: a random mix from APOD's 30-year archive (pictures only; its videos are skipped), in full resolution.
- **The whole Earth today**: the latest photos from the EPIC camera on the DSCOVR spacecraft, a million miles out, shown whole on black so the planet isn't cropped.
- **NASA's image library**: Hubble, Webb, Mars rovers, Jupiter, Saturn, the Sun and more.

Each picture is credited the way NASA asks: "Image: NASA/JPL-Caltech · NASA Image Library", or the named owner for the APOD pictures that have one. Under the credit, a sentence or two from NASA's own description says what you're looking at (deep-space pictures aren't always obvious). The links go to the picture's own page at NASA (its APOD page, its NASA Image Library page, or that day's EPIC page), to more from the same NASA source, and **Learn more on Wikipedia** about what's in the picture (Wikipedia's search, which goes straight to the article when the name matches one). Saving one writes the same credit, and the note says when a picture belongs to someone other than NASA. "Guess where this was taken" doesn't appear on them (they're of space). NASA pictures can be favourites, and move to the website with the rest of your Favorites.

One batch is three requests (about 30 pictures): APOD (the only one that uses a key), one image-library search, and the latest EPIC day. Optional: a free key from [api.nasa.gov](https://api.nasa.gov) in `.env` as `NASA_API_KEY` gives APOD a far higher limit than the shared demo key.

## Install it on your Mac

You need macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`). Xcode itself isn't needed.

1. **Get a free Unsplash access key.** Sign in at [unsplash.com/developers](https://unsplash.com/developers), create an app, and copy its **Access Key**.
2. **Put it in a `.env` file** in this folder (copy `.env.example`):
   ```
   UNSPLASH_ACCESS_KEY=your-access-key
   ```
   `.env` is in `.gitignore`, so the key never goes to GitHub.
3. **Build and install:**
   ```
   ./install.sh
   ```
   This puts **Pale Blue** in `/Applications` and adds a small background helper that opens it when the Mac is idle. Change the idle time any time in Settings → **Start automatically**. (You can also set it in seconds when installing, such as `./install.sh 300`, or `./install.sh 0` for never.)

To remove everything: `./uninstall.sh`

### About the Unsplash limit
A new Unsplash app is in **demo mode**: 50 API requests an hour. Each request brings back up to 30 photos, and photos fetched but not shown yet are saved for next time, so opening the slideshow usually costs no requests at all. If the limit does run out, the slideshow plays photos from its cache until the hour resets (see [Offline and over the limit](#offline-and-over-the-limit)).

---

## Credits
Photos are from [Unsplash](https://unsplash.com/?utm_source=nature_frames&utm_medium=referral) and their photographers. Pale Blue always shows who took each photo and links back to them, as the [Unsplash API guidelines](https://help.unsplash.com/en/articles/2511245-unsplash-api-guidelines) ask.

Weather data by [Open-Meteo.com](https://open-meteo.com/). The small satellite maps come from Apple Maps. Best-guess locations use Claude, by [Anthropic](https://www.anthropic.com/). Zen mode's sounds are generated by the app itself, so they use no recordings or music by anyone else. Music from Spotify plays in your own Spotify app, from your own account.
