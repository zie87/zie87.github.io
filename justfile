# vim: set ft=make :
root_dir := justfile_directory()

# Guile reads and writes files in the encoding of the locale.
export LC_ALL := "C.UTF-8"

# Haunt from `just setup`. These paths don't exist when Haunt comes from Guix.
export PATH := root_dir / ".haunt/bin" + ":" + env("PATH")
export GUILE_LOAD_PATH := root_dir / ".haunt/share/guile/site/3.0" + ":" + env("GUILE_LOAD_PATH", "")
export GUILE_LOAD_COMPILED_PATH := root_dir / ".haunt/lib/guile/3.0/site-ccache" + ":" + env("GUILE_LOAD_COMPILED_PATH", "")

default:
	@just --list

# build Haunt from source into .haunt/ (not needed with Guix)
setup *args:
	tools/setup.sh {{ args }}

# export the Org posts and pages to HTML
export *args:
	emacs -Q --batch -l tools/org-export.el _build {{ args }}

# build the site with Haunt into _build/site
build: export
	haunt build

# build and serve the site at http://127.0.0.1:8080
serve: build
	haunt serve

# like serve, but including the drafts
serve-drafts: (export "drafts")
	haunt build
	haunt serve
