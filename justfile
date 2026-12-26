# vim: set ft=make :

# Container image with the packages from manifest.scm, see the `image` recipe.
# The GitHub workflow has to use the same one, `just check` compares them.
image_ref := trim(read(".container-image"))
workflow := ".github/workflows/pages-deploy.yml"

# Where Haunt isn't installed, the recipes run in the container image. In a
# `guix shell` they run directly.
container := "podman run --rm --init --network host --security-opt label=disable --volume " + quote(justfile_directory() + ":/site") + " --workdir /site " + image_ref
tools := if `command -v haunt || true` == "" { container } else { "" }

# Guile reads and writes files in the encoding of the locale.
export LC_ALL := "C.UTF-8"

default:
	@just --list

# build the site into _build/site
build:
	{{ tools }} just _build

# build the site and check its internal links
check:
	{{ tools }} just _check

# build and serve the site at http://127.0.0.1:8080 (press Ctrl-C twice to stop)
serve: build
	{{ tools }} haunt serve

# like serve, but including the drafts
serve-drafts:
	{{ tools }} just _build drafts
	{{ tools }} haunt serve

_build *args:
	emacs -Q --batch -l tools/org-export.el _build {{ args }}
	haunt build

_check-image:
	@{{ if read(workflow) =~ ("docker://" + image_ref + "\n") { "true" } else { error(workflow + " doesn't use the image from .container-image") } }}

_check: _check-image _build
	python3 tools/check-links.py _build/site

# build the container image with Guix and upload it (needs `skopeo login ghcr.io`)
image tag=`date +%F`:
	#!/usr/bin/env -S sh -eu
	skopeo() { guix shell skopeo -- skopeo "$@"; }
	ref="{{ image_ref }}"
	ref="${ref%%:*}:{{ tag }}"
	if skopeo inspect "docker://$ref" > /dev/null 2>&1; then
	  echo "error: $ref already exists, choose another tag" >&2
	  exit 1
	fi
	archive=$(guix time-machine -C .guix-channels-lock.scm -- \
	  pack -f docker -S /bin=bin -S /usr/bin/env=bin/env -m manifest.scm)
	skopeo --insecure-policy copy "docker-archive:$archive" "docker://$ref"
	echo "$ref" > .container-image
	sed -i "s|docker://.*|docker://$ref|" {{ workflow }}
