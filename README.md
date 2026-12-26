# zie87.github.io

The source of my blog about C++, embedded development and GNU Guix:
<https://zie87.github.io>

Posts are written in [Org](https://orgmode.org). Emacs exports them to HTML and
[Haunt](https://dthompson.us/projects/haunt.html) builds the site from it. The
layout is the [Chirpy](https://github.com/cotes2020/jekyll-theme-chirpy) theme,
ported to Guile Scheme.

## Setup

The build tools are listed in `manifest.scm`. There are two ways to get them:

- **Podman:** install `just` and `podman`. The commands below then run in a
  container image with these tools, which is downloaded on first use.
- **Guix:** run the commands below in `guix shell -m manifest.scm`.

## Usage

```bash
just serve          # build and serve the site at http://127.0.0.1:8080
just serve-drafts   # the same, including drafts/
just build          # only build the site, into _build/site
just check          # build the site and check its internal links
```

Run the command again after changing something; the site isn't rebuilt
automatically.

Pushing to `main` builds, checks and deploys the site to GitHub Pages.

## Changing the build tools

This needs Guix and a GitHub token with the `write:packages` permission:

1. Change `manifest.scm`, or update the pinned Guix version in
   `.guix-channels-lock.scm`.
2. Log in once with `guix shell skopeo -- skopeo login ghcr.io`.
3. Run `just image`. It builds and uploads a new image and writes its name to
   `.container-image` and the GitHub workflow. Commit both files.
