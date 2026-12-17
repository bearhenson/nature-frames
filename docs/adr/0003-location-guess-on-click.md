# 0003. AI location guesses only when the viewer clicks

Date: 2026-12-13 · Status: Accepted

## Context
Many Unsplash photos have no location. Claude can often guess one from the image and its tags, but each guess costs Scott money on the Anthropic API and uses Unsplash requests for clues.

## Decision
"Guess where this was taken" runs only when the viewer clicks it, and only if `ANTHROPIC_API_KEY` is in `.env`. It uses up to 2 Unsplash requests for clues (skipped below 10 left) and one Claude call (`claude-haiku-5-5`), returns a place with a confidence, and caches every answer, including "no guess", so no photo is asked about twice. Guesses are always shown as guesses.

## Consequences
- Costs stay small and predictable: nothing runs in the background.
- These are the only per-photo API calls allowed (see 0002).
- The website can't offer this, since nothing there may spend Scott's money per visitor.
