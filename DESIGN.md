# Pale Blue design

How Pale Blue looks and behaves on screen, as of 18 December 2026. The logo, colours and type for the brand are in `BRAND.md`; what each feature does is in `README.md`; how the code fits together is in `ARCHITECTURE.md`. The website follows the same design (its own `DESIGN.md` covers touch and small screens).

## Principles

- **The photo comes first.** Text and controls stay hidden except the brief credit on each new photo (about 3 seconds), or while the mouse moves. A click on the photo fades everything away a little faster.
- **Calm, never busy.** Slow drift, gentle transitions, nothing that blinks or bounces. Zen mode slows it all further.
- **One look for every control.** Round, frosted "pill" buttons: a dark see-through fill (black at about 28% opacity, 45% on hover) with a thin white edge, a white SF Symbol, and a pointing-hand cursor. Text labels use the same pill shape.
- **Every photo is credited.** The photographer's name and links to Unsplash (or NASA's credit) are always part of the credit, as the Unsplash guidelines ask.
- **Plain words.** Labels say what happens ("Play it outside Zen mode too", "Show them again"), and tooltips give the keyboard shortcut.

## Where things are on screen

| Place | What sits there |
| --- | --- |
| Top left | ✕ close (where a Mac window's close button is), then the "Paused · Space to resume" pill while paused |
| Top right | The hint pill (Esc to exit, ← →, Space, double-click), ⚙︎ Settings; below it ⤓ save, ♥ Favorites, 👎 Not for me, in one right-aligned column |
| Middle | ‹ previous, ❚❚ Pause / ▶ Play, › next, side by side like a video player's. While playing, a thin white ring around Pause fills up until the next photo |
| Bottom left | The credit: category, title (serif), "Photo by … on Unsplash", place with 📍, the small satellite map and local time, then the link pills |
| Bottom right | Weather above the clock (both optional). They stay on, or fade away a chosen number of seconds after each new photo and come back with the controls |

The ✕, ‹ ▶ › and the right-hand column show and fade together with the mouse. The Paused pill stays while paused. Clicking a link or the weather opens the browser or Weather app and closes the slideshow.

## Pause and play

Pause has to be obvious both ways:
- **Paused:** the button turns into ▶, the ring disappears, a "Paused" badge pops up in the middle (when the controls are hidden), and the Paused pill stays in the top-left corner.
- **Playing:** the button shows ❚❚, a "Resuming" badge pops up, and the ring fills up again toward the next photo.

## Settings

A frosted panel over the photo, in five tabs, so each part fits on a screen and is easy to find:

| Tab | What's in it |
| --- | --- |
| Photos | Categories (folded to one line that says what's chosen, such as "♥ Favorites, Nature and 2 more"; click to open, with Edit list and Add your own), time on each photo, transition, filter |
| Zen & Sound | Zen mode, its sound and volume, Play it outside Zen mode too, music from Spotify |
| Screen | Start automatically, Play for, the menu-bar button, clock, weather, fade the date, time and weather, sleep overnight, several displays |
| Favorites | Export and Import ♥ Favorites, Hidden with 👎 |
| About | The tagline, why Pale Blue exists, why "Pale Blue" (Voyager 1's pale blue dot, with Carl Sagan's words in the serif), two pill links (Sagan's Pale Blue Dot at The Planetary Society, Voyager's photo at NASA; they open the browser and end the slideshow), credits |

Every tab keeps the same height, so the panel doesn't jump when switching. Done (or Esc) closes it. The tab last used is remembered while the app runs.

## Motion

- Drift: a slow zoom of about 8% toward the photo's subject (5% in Zen mode) over the photo's time.
- Transitions: Cross-fade (2 s), Fade to Black, Slide, Push or Zoom; Zen mode always uses a 4-second cross-fade. Going back with ← makes Slide and Push come from the left.
- Controls fade in over 0.4 s and out over 1.6 s (0.7 s after a click on the photo).
- Badges pop in, hold about a second, and fade.

## Type and colour

- Titles: a serif (New York), like a gallery caption. Everything else: the system font (SF Pro).
- White text with a soft dark shadow, on a dark gradient at the bottom of the screen, so it reads on any photo.
- Accent colours only where they carry meaning: ♥ fills red, the remove ⊖ in Edit list is red.

## Keeping the Mac app and the website alike

The two share this design: the same controls in the same places, the same Settings tabs, the same words. Where they differ, it's because of the platform: the Mac has ✕, the menu-bar button and Spotify; the website has touch gestures, the Home Screen app and phone-sized layouts. Change both together, and note any gap in the Parity section of `ROADMAP.md`.
