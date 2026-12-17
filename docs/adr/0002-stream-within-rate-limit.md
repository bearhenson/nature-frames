# 0002. Stream photos within Unsplash's demo limit, with a small cache

Date: 2026-12-13 · Status: Accepted

## Context
The first version used downloaded photos. Streaming from Unsplash gives endless fresh photos, but the demo key allows 50 requests an hour, shared with the website, and the slideshow opens every time the Mac goes idle.

## Decision
Photos stream from Unsplash in batches of 30 per request, one pool per category, with no per-photo API calls. Photos fetched but not shown are saved (`upcoming.json`) so a launch costs nothing, and the last 100 shown are cached (about 150 to 250 MB) for the ← history and for when Unsplash can't be reached. Image URLs are hotlinked as the Unsplash guidelines ask.

## Consequences
- Fresh photos all day within the limit, and the slideshow still works offline from the cache.
- Every new feature has to fit the budget: anything that adds a request per photo or per launch needs a new decision.
- The cache must not grow, and photos aren't stored anywhere else without asking.
