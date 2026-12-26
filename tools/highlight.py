#!/usr/bin/env python3
"""Highlight code blocks with Pygments for tools/org-export.el.

Reads a JSON list of {"language", "code"} objects from stdin and writes a JSON
list of HTML strings to stdout. Handling all blocks of all posts in one call
avoids starting Python once per block.
"""

import html
import json
import sys

from pygments.lexers import get_lexer_by_name
from pygments.token import STANDARD_TYPES, Text, Whitespace
from pygments.util import ClassNotFound

ALIASES = {"plaintext": "text"}


def css_class(token):
    """Return the short CSS class of TOKEN, or "" if it needs no markup."""
    if token in Whitespace or token is Text:
        return ""
    while token not in STANDARD_TYPES:
        token = token.parent
    return STANDARD_TYPES[token]


def highlight(language, code):
    lexer = get_lexer_by_name(
        ALIASES.get(language, language), stripnl=False, ensurenl=False
    )
    result = []
    for token, text in lexer.get_tokens(code):
        name = css_class(token)
        text = html.escape(text, quote=False)
        result.append(f'<span class="{name}">{text}</span>' if name else text)
    return "".join(result)


def main():
    blocks = json.load(sys.stdin)
    try:
        json.dump([highlight(b["language"], b["code"]) for b in blocks], sys.stdout)
    except ClassNotFound as error:
        sys.exit(f"highlight.py: {error}")


if __name__ == "__main__":
    main()
