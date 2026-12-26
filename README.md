# zie87.github.io

The source of my blog about C++, embedded development and GNU Guix:
<https://zie87.github.io>

Posts are written in [Org](https://orgmode.org). Emacs exports them to HTML and
[Haunt](https://dthompson.us/projects/haunt.html) builds the site from it. The
layout is the [Chirpy](https://github.com/cotes2020/jekyll-theme-chirpy) theme,
ported to Guile Scheme.

## Setup

On Fedora:

```bash
sudo dnf install emacs-nw guile30-devel just python3-pygments autoconf automake gcc make pkgconf texinfo
just setup   # builds Haunt into .haunt/
```

With Guix (untested), run the commands below in `guix shell -m manifest.scm`
instead.

## Usage

```bash
just serve          # build and serve the site at http://127.0.0.1:8080
just serve-drafts   # the same, including drafts/
just build          # only build the site, into _build/site
```

Run the command again after changing something; the site isn't rebuilt
automatically.
