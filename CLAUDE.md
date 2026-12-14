# Nature Frames: notes for Claude

## What this is
A native macOS app (Swift and AppKit) that shows a full-screen slideshow of photos streamed from the Unsplash API. A small background helper opens it after the Mac has been idle. It's a "screen saver you can click": the credit and links let people jump to the photographer on Unsplash.

The owner isn't a Swift developer. So:
- Explain what you changed in plain language, briefly, and say how to try it (usually `./install.sh`, then open Nature Frames).
- Prefer small, focused changes. One feature or fix per branch and pull request.

## Hard constraints
- **Never commit or print the Unsplash access key or the Anthropic API key.** Both live in `.env` (gitignored). `install.sh` stores only the *path* to `.env` in the app's defaults (`EnvFile`), never the key. Don't add the key to code, logs, screenshots or commit messages.
- **No Xcode project and no dependencies.** It builds with `swiftc` from the Command Line Tools (`build.sh`). Don't add Swift packages, CocoaPods or an `.xcodeproj` without asking.
- **Only a small cache on disk.** Photos stream from Unsplash. `PhotoCache` keeps the last 100 photos shown (about 150 to 250 MB) in `~/Library/Caches/Nature Frames/Photos`, for when Unsplash is unavailable, plus the photos fetched but not yet shown (`upcoming.json`), so a launch doesn't cost API requests. Don't grow it or store photos anywhere else without asking.
- **Follow the Unsplash API guidelines:** hotlink the image URLs Unsplash returns, always show the photographer's name with a link to their profile, and add `utm_source=nature_frames&utm_medium=referral` to every Unsplash link (`Unsplash.withUTM`). Skip Unsplash+ (premium) photos.
- **Respect the demo rate limit (50 requests an hour).** Batch requests (30 photos each), don't add per-photo API calls, keep the saved upcoming photos, and keep the cache fallback in `Feed`. The slideshow opens on every idle start, so anything a launch fetches is multiplied by how often the Mac goes idle.
- **The photo comes first.** Text and controls stay hidden except for the brief credit on each new photo, or when the mouse moves.
- **Only Esc ends the slideshow.** A click on the photo shows the controls, or fades them away if they're up; other keys show them; ← and → (and the ‹ › buttons) browse. Clicking an Unsplash link also closes it, because the browser opens.
- **Keep `README.md` current.** Every change that adds, removes or changes a feature also updates the Features list in `README.md`, in the same commit. Tick off `ROADMAP.md` items as they're done.

## Map
- `Sources/App/main.swift`: app setup, one borderless window per display at screen-saver level (or one panorama led by the main display when `Settings.spanDisplays` is on), keeping the display awake for the "Play for" time (`Settings.playMinutes`, saved as `KeepDisplayAwakeMinutes`, 0 = until Esc), quitting when the Mac's screen saver starts, or the Mac locks or sleeps
- `Sources/App/SlideshowView.swift`: the slideshow (drift, transitions in `transition(from:to:backward:)`, credit, location link, hint, gear, arrow-key history, ‹ › buttons, pause, ♥ and save buttons, click-to-hide, panorama leader and followers, keyboard and mouse)
- `Sources/App/SettingsPanel.swift`: the Settings panel (duration, idle start, categories with an Edit list mode that removes them, saved as `HiddenTopics`, filter). The access key field is hidden behind `SettingsPanel.showKeyField`
- `Sources/App/Settings.swift`: saved settings (`UserDefaults`, domain `local.natureframes`), the transition styles and the photo filters (Core Image)
- `Sources/App/Feed.swift`: the photo stream shared by all screens. One pool of photos per category, dealt in a shuffled turn so categories mix; each pool refills itself (30 photos, one request) when low. Preloads images and handles rate limits and offline
- `Sources/App/Saver.swift`: the save button's work: downloads the full-size photo (`urls.full`), calls the photo's `download_location` (required by the Unsplash guidelines for downloads), and writes the image and a Markdown note to `~/Downloads/Nature Frames`
- `Sources/App/LocationGuess.swift`: best-guess locations for photos with none, **only when the viewer clicks "Guess where this was taken"** (the owner pays for the Anthropic API, so never call it automatically or in the background): first 2 Unsplash requests for clues (`Unsplash.locationClues`: the photo's tags and collections, and related photos; skipped below 10 requests left), then one Claude Messages API call per photo (model `claude-haiku-5-5`, the image by URL plus the clues, structured JSON output with a place, a confidence of high, medium or low, and the clues used), only when `ANTHROPIC_API_KEY` is in `.env`. These on-click requests are the only per-photo API calls allowed. Answers, including "no guess", are kept in `~/Library/Caches/Nature Frames/guesses-v2.json` so no photo is asked about twice. Guesses must always be shown as guesses
- `Sources/App/Focus.swift`: smart drift: finds the photo's subject with Vision's attention-based saliency (on the Mac, off the main thread in `Feed.load`), so `present` can zoom toward it
- `Sources/App/WorldCard.swift`: "where in the world" in the credit: an Apple Maps satellite snapshot with a pin (cached in memory), and the local time there from `/usr/share/zoneinfo/zone.tab` (nearest zone in the photo's country), refined by `CLGeocoder` at most once every 15 seconds
- `Sources/App/Favorites.swift`: ♥ Favorites: the photos' Unsplash details only (no images, up to 1,000) in `~/Library/Application Support/Nature Frames/favorites.json`, plus export and import of a Favorites file to move them to the website or another Mac
- `Sources/App/Bedtime.swift`: the sleep schedule (`Settings.sleepOn`, `sleepFrom`, `sleepUntil`, minutes after midnight, saved as `SleepScheduleOn`, `SleepFrom`, `SleepUntil`): black screen and no photo loads overnight, Space or a menu-bar start (`--now`) shows photos until the morning. The idle helper also skips starting during those hours
- `Sources/App/Weather.swift`: weather in the corner from Open-Meteo (free, no key; credit "Weather data by Open-Meteo.com"): Off, Temperature or Temperature and sky (`Settings.weather`, saved as `Weather`), for the place typed in Settings (`WeatherPlace`, found with Open-Meteo's geocoding), at most one request every 30 minutes, the last answer kept in `WeatherLast`, none while asleep. Never use Unsplash requests for it
- `Sources/App/Hidden.swift`: "Not for me" (👎): hidden photo IDs and photographer usernames, in the app's preferences (`HiddenPhotos`, `HiddenPhotographers`). `Feed` skips them everywhere, and the slideshow moves on when the photo on screen is hidden
- `Sources/App/PhotoCache.swift`: the cache on disk: recent photos (image and details) for replay, and the upcoming photos saved between launches
- `Sources/App/Unsplash.swift`: Unsplash API client, access key loading, topic list and cache. Categories are fetched with `/photos/random?query=<category name>`, not `/topics/{slug}/photos`: topic photo lists don't include `location`, and the random endpoint ignores its `topics` filter. Categories listed in `TopicStore.accounts` (NASA) are an Unsplash account's own photos instead (`username=`), and their links go to that account
- `Sources/Watcher/main.swift`: the idle helper (`natureframes-idle`), run by a LaunchAgent. It re-reads `IdleSeconds` from the app's preferences every 5 seconds, so the Settings choice applies without a restart (0 = never), skips the sleep hours, and shows the menu-bar button (⛰, `MenuBarIcon`) whose Start Slideshow and Settings… open the app with `--now` (photos even at night) and `--settings`. It runs as an `NSApplication` and shares the app's bundle ID, so `isRunning` leaves out its own process
- `build.sh`, `install.sh`, `uninstall.sh`: build into `build/`, install to `/Applications` plus the LaunchAgent `local.natureframes.idle`, remove everything
- `saver-legacy/`: an earlier `.saver` screen saver version that used downloaded photos. Not built; kept in case we return to a true screen saver

## Workflow
1. Start from an up-to-date `main` and create a branch named for the change (e.g. `arrow-key-history`).
2. Make the change, update `README.md` if a feature changed, then run `./build.sh` to check it compiles.
3. Run `./install.sh` and open Nature Frames to try it. `NF_OPEN_SETTINGS=1 "/Applications/Nature Frames.app/Contents/MacOS/Nature Frames"` opens Settings at launch, and `NF_TEST_SAVE=1` presses Save on the first photo. Test runs take over the whole screen, so keep them short and don't start them while the owner is using the Mac without saying so first.
4. Commit with a clear message and open a pull request.
