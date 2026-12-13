#!/usr/bin/env python3
"""Turn the credits.md files into catalogue.json for the Nature Frames slideshow.

Usage: python3 build_catalogue.py OUTPUT_JSON
Reads ../unsplash-nature/credits.md and ../unsplash-flora-fauna/credits.md.
"""

import json
import re
import sys
import urllib.parse
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
SETS = {"unsplash-nature": "Nature", "unsplash-flora-fauna": "Flora & Fauna"}

# theme label in file names -> (display name, Unsplash search slug)
THEMES = {
    "forest": ("Forest", "forest"),
    "ocean": ("Ocean", "ocean"),
    "mountains": ("Mountains", "mountains"),
    "river": ("River", "river"),
    "aurora": ("Aurora", "aurora-borealis"),
    "wildlife": ("Wildlife", "wildlife"),
    "birds": ("Birds", "birds"),
    "flowers": ("Flowers", "flowers"),
    "wildflowers": ("Wildflowers", "wildflowers"),
    "flowering-tree": ("Flowering trees", "flowering-tree"),
    "cherry-blossom": ("Cherry blossom", "cherry-blossom"),
}

ROW = re.compile(
    r"^\| `(?P<file>[^`]+)` \| \[(?P<name>(?:\\\||[^\]])+)\]\((?P<profile>https://unsplash\.com/@(?P<user>[^)]+))\) "
    r"\| .*? \| \[(?P<id>[A-Za-z0-9_-]+)\]\((?P<photo>https://unsplash\.com/photos/[^)]+)\) \|$"
)


def title_from(photo_url, photo_id, fallback):
    slug = photo_url.rsplit("/", 1)[-1]
    if slug.endswith("-" + photo_id):
        slug = slug[: -len(photo_id) - 1]
    elif slug == photo_id:
        slug = fallback
    words = slug.replace("-", " ").strip()
    return (words[:1].upper() + words[1:]) if words else fallback


def main():
    out = Path(sys.argv[1])
    photos = []
    for folder, set_name in SETS.items():
        credits = PROJECT / folder / "credits.md"
        for line in credits.read_text().splitlines():
            m = ROW.match(line)
            if not m:
                if line.startswith("| `"):
                    sys.exit(f"Could not parse credit row in {credits}:\n{line}")
                continue
            theme = next((t for t in sorted(THEMES, key=len, reverse=True)
                          if re.match(rf"\d+-{re.escape(t)}-", m["file"])), None)
            if theme is None:
                sys.exit(f"Unknown theme in file name: {m['file']}")
            theme_name, slug = THEMES[theme]
            similar = "https://unsplash.com/s/photos/" + urllib.parse.quote(slug) + \
                      "?license=free&orientation=landscape"
            photos.append({
                "file": f"{folder}/{m['file']}",
                "set": set_name,
                "theme": theme,
                "themeName": theme_name,
                "title": title_from(m["photo"], m["id"], theme_name),
                "photographer": m["name"].replace("\\|", "|"),
                "username": m["user"],
                "profileURL": m["profile"],
                "photoURL": m["photo"],
                "similarURL": similar,
            })
            if not (PROJECT / photos[-1]["file"]).exists():
                sys.exit(f"Missing photo file: {photos[-1]['file']}")
    out.write_text(json.dumps(photos, indent=1, ensure_ascii=False))
    print(f"catalogue.json: {len(photos)} photos")


if __name__ == "__main__":
    main()
