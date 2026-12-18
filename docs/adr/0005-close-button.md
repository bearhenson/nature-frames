# 0005. A ✕ close button as well as Esc

Date: 2026-12-18 · Status: Accepted

## Context
Until now only Esc ended the slideshow, so nothing on screen could close it by accident. But someone who doesn't know about Esc had no way to close it with the mouse, and Scott asked for a close button.

## Decision
A round ✕ button sits in the top-left corner, where a Mac window's close button is, in the same style as the other buttons. It shows and fades with the other controls (only after the mouse moves) and closes Pale Blue exactly as Esc does. The rule is now "only Esc or the ✕ button ends the slideshow".

## Consequences
- Closing is easy to discover, and the top-left corner matches what Mac users expect.
- A stray click on the photo still doesn't close it: the ✕ is hidden until the mouse moves, and it's small and in a corner.
- The Paused pill moved just right of the ✕.
- The website has no ✕: a web page is closed with the browser.
