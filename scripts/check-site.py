#!/usr/bin/env python3
"""Simple checks for the Basorun 1995 Set website.

- every internal link in every HTML file points at a file that exists
- every inline <script> block parses as JavaScript (node --check)
- every file listed in the service worker cache exists, and every page
  at the site root is listed in the cache
- the files the site needs are all present

Run from the repo root:  python3 scripts/check-site.py
"""
import re
import subprocess
import sys
import tempfile
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REQUIRED = [
    "index.html",
    "styles.css",
    "manifest.webmanifest",
    "pay.html",
    "dues.html",
    "album.html",
    "logo.svg",
    "icon.svg",
    "sw.js",
    "CNAME",
]

errors = []


def fail(msg):
    errors.append(msg)


class LinkParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []

    def handle_starttag(self, tag, attrs):
        d = dict(attrs)
        for attr in ("href", "src"):
            if attr in d:
                self.links.append(d[attr])


def check_links(page):
    parser = LinkParser()
    parser.feed(page.read_text(encoding="utf-8"))
    for link in parser.links:
        if not link or link.startswith(
            ("http://", "https://", "mailto:", "tel:", "#", "data:")
        ):
            continue
        target = link.split("#")[0].split("?")[0]
        if not target:
            continue
        path = (page.parent / target).resolve()
        try:
            path.relative_to(ROOT.resolve())
        except ValueError:
            continue  # link points outside the site
        if not path.exists():
            fail(f"{page.name}: link to missing file '{link}'")


def check_scripts(page):
    text = page.read_text(encoding="utf-8")
    blocks = re.findall(r"<script>(.*?)</script>", text, re.S)
    for i, block in enumerate(blocks, 1):
        if not block.strip():
            continue
        with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as f:
            f.write(block)
            tmp = f.name
        r = subprocess.run(["node", "--check", tmp], capture_output=True, text=True)
        if r.returncode != 0:
            fail(f"{page.name}: script block {i} has a JavaScript error:\n{r.stderr.strip()}")


def check_cache():
    sw = (ROOT / "sw.js").read_text(encoding="utf-8")
    cached = re.findall(r'"(\./[^"]+)"', sw)
    for entry in cached:
        if not (ROOT / entry[2:]).exists():
            fail(f"sw.js: cached file '{entry}' does not exist")
    for page in ROOT.glob("*.html"):
        if "./" + page.name not in cached:
            fail(f"sw.js: page '{page.name}' is not in the offline cache list")


def main():
    for name in REQUIRED:
        if not (ROOT / name).exists():
            fail(f"missing required file '{name}'")
    for page in sorted(ROOT.glob("*.html")):
        check_links(page)
        check_scripts(page)
    check_cache()
    if errors:
        print("Site checks FAILED:")
        for e in errors:
            print(" - " + e)
        return 1
    print("Site checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
