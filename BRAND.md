# Pale Blue: logo and brand guidelines

Pale Blue is the new name for Nature Frames, for both the Mac app and the website (Pale Blue · Web). The name comes from Carl Sagan's "pale blue dot": on 14 February 1990, Voyager 1 looked back from about 6 billion km and photographed Earth as a speck less than a pixel wide, sitting in a band of scattered sunlight. The app shows the planet, and the sky around it, one calm photo at a time.

**Tagline:** The whole world, slowly.

## The logo

The mark is that photograph, simplified: a deep-space circle, a soft band of sunlight, and one pale blue dot.

| File | What it is | Use it for |
|---|---|---|
| `brand/pale-blue-mark.svg` | The round mark, full colour | The main logo: About screens, the README, social avatars |
| `brand/pale-blue-mark.png` | The round mark as a 512 px picture | READMEs, Notion and anywhere SVG isn't shown |
| `brand/pale-blue-app-icon.svg` | The square app icon artwork | Home Screen and favicon artwork, anywhere a square is needed |
| `brand/AppIcon-1024.png` | The Mac app icon (rounded tile with shadow, Apple's icon grid) | Reference for the Mac's `Resources/AppIcon.icns` |
| `brand/pale-blue-mark-on-dark.svg` | The mark drawn in light lines, for dark or tinted grounds | Dark panels and menus (the website's Settings header), where the full-colour circle would disappear |
| `brand/pale-blue-wordmark.svg` | The mark with "Pale Blue" beside it | Headers, the website, anywhere the name must be read |
| `brand/pale-blue-mono.svg` | One colour (uses `currentColor`) | Small sizes, the Mac menu bar, on photos, print in one ink |

The same files are in both repositories (`pale-blue` and `pale-blue-web`). Change them in both.

## Clear space and size

- **Clear space:** keep empty space around the mark of at least a quarter of its width on every side. Around the wordmark, at least the height of the dot's circle doubled.
- **Smallest sizes:** the full-colour mark down to 24 px; below that (16 to 23 px, the menu bar, favicons) use the one-colour mark. The wordmark no narrower than 120 px.

## Colours

| Name | Hex | Role |
|---|---|---|
| Deep space | `#0E1A2B` | Backgrounds, the mark's circle, text on light grounds |
| Pale blue | `#A9D4F5` | The dot. Links and highlights on dark grounds |
| Sunbeam | `#E8C9A0` | The band of light only (always fading out at both ends) |
| Mist | `#EAF3FB` | Light backgrounds, text on dark grounds |

The dot is always pale blue (`#A9D4F5`), or the single colour of the one-colour mark. Never recolour it on its own.

## Type

- **Fraunces** (semibold 600) for the name and large headings.
- **Inter** for everything else, set small: the photo comes first.
- On the Mac, the system font (SF Pro) stands in for Inter in the app's own controls.

## On top of photos

- The interface stays hidden except for brief credits, so the logo rarely appears over a photo. When it does (an About card, a share image), put it in a corner, small, at about 85% opacity, never over the photo's subject.
- Over a busy or light photo, use the one-colour mark in white on a soft dark scrim, not the full-colour mark.

## Don't

- Don't stretch, rotate or tilt the mark, or change the angle of the beam.
- Don't add shadows, outlines, glows or gradients beyond those in the files (the Mac app icon's own shadow is part of Apple's icon style).
- Don't put the full-colour mark on mid-tone or busy backgrounds where the circle disappears.
- Don't move the dot out of the beam, or add more dots.
- Don't write the name as "PaleBlue", "Paleblue" or "PALE BLUE" in running text: it's **Pale Blue**, two words. The website is **Pale Blue · Web**.

## What kept the old name, on purpose

These are invisible to people using the apps, and changing them would lose settings or break links, so they still say Nature Frames:

- Mac: the settings domain and bundle IDs (`local.natureframes`, `local.natureframes.idle`), so Settings, Favorites, hidden photos and permissions carry over.
- Both: the Unsplash referral tag (`utm_source=nature_frames`), which must match the app registered with Unsplash. Change it only together with the app name on Unsplash.
- Both: the Favorites file format name (`nature-frames-favorites`), so files exported before the rename still import.
- Web: the browser storage keys (`natureframes-web…`), so each visitor keeps their settings and Favorites, and the search Worker's name (`nature-frames-search`).

The Mac app moves its own folders (`~/Library/Application Support` and `~/Library/Caches`) to "Pale Blue" on its first launch after the rename. Photos saved before the rename stay in `~/Downloads/Nature Frames`.
