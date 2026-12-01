#!/usr/bin/env bash
# Builds and installs (or updates) every manually built app: runs each script in
# man_builds/. Stops at the first failing build.
# The makepkg builds put their packages in ~/.cache/man_builds/packages; afterwards
# only the newest two versions of each are kept (current and previous, for a downgrade:
# sudo pacman -U <file>), like clear_cache.hook does for pacman's cache.
set -euo pipefail

dir="$(cd "$(dirname "$0")" && pwd)/man_builds"

for build in "$dir"/*.sh; do
    echo "==> $(basename "$build" .sh)"
    bash "$build"
done

packages="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/packages"
if [[ -d $packages ]]; then
    paccache -rk2 -c "$packages"
fi
