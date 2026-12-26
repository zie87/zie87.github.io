#!/usr/bin/env bash
#
# Build Haunt and guile-lib from source into .haunt/ for systems without Guix.
# The versions match the Guix packages listed in manifest.scm.
#
# Usage: tools/setup.sh [--force]

set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
prefix="$root/.haunt"
src="$prefix/src"
stamp="$prefix/installed"

# The release tarball ships a working configure script. Regenerating it from the
# git checkout fails with current gettext macros.
guile_lib_version=0.2.8.1
guile_lib_url=https://download.savannah.gnu.org/releases/guile-lib/guile-lib-$guile_lib_version.tar.gz
guile_lib_sha256=1374c2d839e6a33d190cd1dabd9c7f87753f8384f55b866f3e142155c22b49b1

haunt_url=https://git.dthompson.us/haunt.git
haunt_tag=v0.4.0
haunt_commit=100da093a804f04d3b10c9db49da663f2246c446

wanted="guile-lib $guile_lib_sha256 haunt $haunt_commit"
if [[ "${1:-}" != --force && -f "$stamp" && "$(cat "$stamp")" == "$wanted" ]]; then
  echo "Haunt $haunt_tag is already installed in .haunt/ (use --force to rebuild)"
  exit 0
fi

# Fedora installs Guile 3.0 with a version suffix, other systems without.
find_program() {
  local name
  for name in "$@"; do
    if command -v "$name"; then return; fi
  done
  echo "error: none of these programs was found: $*" >&2
  return 1
}
GUILE=$(find_program guile3.0 guile-3.0 guile)
GUILD=$(find_program guild3.0 guild-3.0 guild)
GUILE_CONFIG=$(find_program guile-config3.0 guile-config-3.0 guile-config)
export GUILE GUILD GUILE_CONFIG GUILE_TOOLS="$GUILD"
export GUILE_AUTO_COMPILE=0

site="$prefix/share/guile/site/3.0"
ccache="$prefix/lib/guile/3.0/site-ccache"
export GUILE_LOAD_PATH="$site${GUILE_LOAD_PATH:+:$GUILE_LOAD_PATH}"
export GUILE_LOAD_COMPILED_PATH="$ccache${GUILE_LOAD_COMPILED_PATH:+:$GUILE_LOAD_COMPILED_PATH}"

fetch_guile_lib() {
  local archive="$src/guile-lib.tar.gz"
  curl --fail --silent --show-error --location --output "$archive" "$guile_lib_url"
  echo "$guile_lib_sha256  $archive" | sha256sum --check --quiet
  rm -rf "$src/guile-lib"
  mkdir "$src/guile-lib"
  tar -xzf "$archive" -C "$src/guile-lib" --strip-components=1
}

fetch_haunt() {
  rm -rf "$src/haunt"
  git -c advice.detachedHead=false clone --quiet --depth 1 \
    --branch "$haunt_tag" "$haunt_url" "$src/haunt"
  local actual
  actual=$(git -C "$src/haunt" rev-parse HEAD)
  if [[ "$actual" != "$haunt_commit" ]]; then
    echo "error: Haunt $haunt_tag is commit $actual, expected $haunt_commit" >&2
    return 1
  fi
}

mkdir -p "$src"
rm -f "$stamp"

echo "Fetching guile-lib $guile_lib_version and Haunt $haunt_tag"
fetch_guile_lib
fetch_haunt

echo "Building guile-lib"
cd "$src/guile-lib"
./configure --prefix="$prefix"
make -j"$(nproc)" moddir="$site" godir="$ccache"
make install moddir="$site" godir="$ccache"

echo "Building Haunt"
cd "$src/haunt"
./bootstrap
./configure --prefix="$prefix" --libdir="$prefix/lib"
make -j"$(nproc)"
make install

echo "$wanted" > "$stamp"
echo "Installed Haunt $haunt_tag in .haunt/"
