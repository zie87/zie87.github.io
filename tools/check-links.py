#!/usr/bin/env python3
"""Check the internal links of a built site.

Usage: check-links.py SITE-DIR

Reports links, images, scripts and styles whose file is missing, and links to
an anchor that the target page doesn't have.
"""

import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit

HOST = "site.invalid"


class Page(HTMLParser):
    def __init__(self, path):
        super().__init__()
        self.ids = set()
        self.links = []
        self.feed(path.read_text(encoding="utf-8"))

    def handle_starttag(self, tag, attrs):
        for name, value in attrs:
            if name == "id":
                self.ids.add(value)
            elif name in ("href", "src") and value:
                self.links.append(value)


def main():
    site = Path(sys.argv[1])
    pages = {path: Page(path) for path in sorted(site.rglob("*.html"))}
    if not pages:
        sys.exit(f"error: no pages in {site}")
    errors = 0
    for path, page in pages.items():
        for link in page.links:
            base = f"https://{HOST}/{path.relative_to(site).as_posix()}"
            url = urlsplit(urljoin(base, link))
            if url.scheme != "https" or url.netloc != HOST:
                continue
            target = site / unquote(url.path).lstrip("/")
            if url.path.endswith("/"):
                target /= "index.html"
            anchor = unquote(url.fragment)
            if not target.is_file():
                problem = "missing file"
            elif anchor and target in pages and anchor not in pages[target].ids:
                problem = "missing anchor"
            else:
                continue
            print(f"{path.relative_to(site)}: {problem}: {link}", file=sys.stderr)
            errors += 1
    if errors:
        sys.exit(f"error: {errors} broken internal link(s)")
    print(f"Checked {len(pages)} pages, all internal links work")


if __name__ == "__main__":
    main()
