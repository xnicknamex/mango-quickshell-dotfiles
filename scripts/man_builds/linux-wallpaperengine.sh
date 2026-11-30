#!/usr/bin/env bash
# Builds and installs linux-wallpaperengine (https://github.com/Almamu/linux-wallpaperengine)
# with the Arch PKGBUILD from its own repo (packaging/archlinux) as a pacman package:
# /opt/linux-wallpaperengine plus the start script /usr/bin/linux-wallpaperengine.
# Install and update: in ~/.cache/man_builds/linux-wallpaperengine, repo/ is the pulled
# clone (PKGBUILD, current commit), build/ is makepkg's folder. The build is skipped when
# the installed version is the current commit and the PKGBUILD did not change. The kept
# build folder makes rebuilds incremental (CEF, the prebuilt Chromium for web
# wallpapers, is not downloaded again).
set -euo pipefail

dir="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/linux-wallpaperengine"
repo="$dir/repo"
build="$dir/build"

if [[ -d "$repo/.git" ]]; then
    git -C "$repo" pull --ff-only
else
    git clone https://github.com/Almamu/linux-wallpaperengine.git "$repo"
fi

# Installed version, e.g. r592.fe32484-1: the commit is the last field (git describe: "g<hash>")
installed="$(pacman -Q linux-wallpaperengine-git 2>/dev/null | cut -d' ' -f2 || true)"
hash="${installed%-*}"
hash="${hash##*.}"
hash="${hash#g}"
current="$(git -C "$repo" rev-parse HEAD)"

# makepkg writes the computed pkgver into its copy, so compare without that line
if [[ -n $installed && -n $hash && $current == "$hash"* && -f $build/PKGBUILD ]] \
    && [[ "$(grep -v '^pkgver=' "$repo/packaging/archlinux/PKGBUILD")" == "$(grep -v '^pkgver=' "$build/PKGBUILD")" ]]; then
    echo "linux-wallpaperengine $installed is already the newest"
    exit 0
fi

mkdir -p "$build"
cp "$repo/packaging/archlinux/PKGBUILD" "$build/PKGBUILD"
(cd "$build" && makepkg -si --force)
