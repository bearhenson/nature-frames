# Decision records

Short notes on the big choices in Pale Blue: what we decided, why, and what it costs us. One file per decision, numbered in order. When a decision changes, write a new record that replaces the old one, and mark the old one "Replaced by" the new number rather than deleting it.

| No. | Decision | Status |
| --- | --- | --- |
| 0001 | `0001-swiftc-no-xcode.md`: a native Swift app built with `swiftc`, no Xcode project or packages | Accepted |
| 0002 | `0002-stream-within-rate-limit.md`: stream photos within Unsplash's demo limit, with a small cache | Accepted |
| 0003 | `0003-location-guess-on-click.md`: AI location guesses only when the viewer clicks | Accepted |
| 0004 | `0004-keep-old-identifiers.md`: keep the Nature Frames identifiers after the rename | Accepted |
| 0005 | `0005-close-button.md`: a ✕ close button as well as Esc | Accepted |

## Writing a new one

Name it `docs/adr/NNNN-short-title.md` with the next number, create its Project Docs page in Notion first, and add a row above. Each record has:
- a title with its number, and a line with the date and status (Proposed, Accepted, or Replaced by NNNN)
- **Context:** the problem and what pushed us to decide
- **Decision:** what we chose, in a sentence or two
- **Consequences:** what gets easier, what gets harder, and what we gave up
