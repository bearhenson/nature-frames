# Nature Frames 🏔️

A full-screen photo slideshow for the Mac that streams beautiful photos from [Unsplash](https://unsplash.com/?utm_source=nature_frames&utm_medium=referral). It starts by itself when your Mac sits idle, keeps each photo front and center, and lets you jump to the photographer's work on Unsplash when something inspires you.

Nothing is stored on your Mac. Every photo comes fresh from Unsplash.

---

## Features

### The slideshow
- **Full-screen photos on every display**, each screen showing a different photo.
- **A slow drift** on each photo, and a **transition** of your choice between them.
- **The photo comes first.** The title and photographer credit show for about 3 seconds, then fade away.
- **Where it was taken.** When the photographer added a location (about two photos in three), it shows under the credit with a 📍 pin. Click it to open the spot in **Google Maps**.
- **Starts when the Mac is idle**, after the time you choose in Settings (1½ minutes at first). It stays out of the way when the screen is locked or asleep, when the Mac's own screen saver is running, or while a video is playing.
- Keeps the display awake for 10 minutes, then lets the Mac's normal display sleep take over.

### Keyboard and mouse
- **← and →** go to the previous and next photo. The last 12 photos on each screen are kept for going back.
- **Esc** is the only key that ends the slideshow. A hint in the top-right corner says so when the slideshow starts and whenever the controls are showing.
- **Move the mouse** (or click, or press another key) to bring back the credit and the links:
  - **More by the photographer** opens their Unsplash profile.
  - **This photo & related images** opens the photo's Unsplash page.
  - **More of this category** opens the Unsplash topic, such as Nature or Animals.
  Clicking a link opens it in your default browser and closes the slideshow.

### Settings (the ⚙︎ gear, top right)
- **Time on each photo**: 5 seconds to 2 minutes. It applies right away.
- **Start automatically**: how long the Mac must be idle before the slideshow starts, from 1 minute to 1 hour, or **Never**. It applies right away, with no restart.
- **Categories**: any mix of Unsplash topics, such as Nature, Animals, Travel and Textures. Photos from all the chosen categories are mixed together from the first photo on, each category taking its turn in a shuffled order. The slideshow switches as soon as you tick a box. With none checked, any photo can show.
- **Transition**: how one photo gives way to the next: **Cross-fade**, **Fade to Black**, **Slide** (the new photo slides in over the old one), **Push** (the new photo pushes the old one off the screen) or **Zoom** (the new photo settles in from slightly larger). Going back with ← makes Slide and Push come from the left.
- **Filter**: Original, Ansel Adams (dramatic black and white), Sepia, Moody, Faded Film and Vintage. It applies right away.
- Esc or Done closes Settings.

---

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
   This puts **Nature Frames** in `/Applications` and adds a small background helper that opens it when the Mac is idle. Change the idle time any time in Settings → **Start automatically**. (You can also set it in seconds when installing, such as `./install.sh 300`, or `./install.sh 0` for never.)

To remove everything: `./uninstall.sh`

### About the Unsplash limit
A new Unsplash app is in **demo mode**: 50 API requests an hour. Each request brings back up to 30 photos, so that's plenty for a slideshow. If the limit runs out, Nature Frames replays recent photos until the hour resets.

---

## Credits
Photos are from [Unsplash](https://unsplash.com/?utm_source=nature_frames&utm_medium=referral) and their photographers. Nature Frames always shows who took each photo and links back to them, as the [Unsplash API guidelines](https://help.unsplash.com/en/articles/2511245-unsplash-api-guidelines) ask.
