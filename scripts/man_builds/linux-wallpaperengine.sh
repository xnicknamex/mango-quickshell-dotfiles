#!/usr/bin/env bash
# Builds and installs linux-wallpaperengine (https://github.com/Almamu/linux-wallpaperengine)
# with the Arch PKGBUILD from its own repo (packaging/archlinux) as a pacman package:
# /opt/linux-wallpaperengine plus the start script /usr/bin/linux-wallpaperengine.
# Install and update: in ~/.cache/man_builds/linux-wallpaperengine, repo/ is the pulled
# clone (PKGBUILD, current commit), build/ is makepkg's folder. The build is skipped when
# the installed version is the current commit and the PKGBUILD did not change. The kept
# build folder makes rebuilds incremental (CEF, the prebuilt Chromium for web
# wallpapers, is not downloaded again).
# Built packages go to ~/.cache/man_builds/packages (update_man_builds.sh keeps the
# newest two versions of each, so the previous one is there for a downgrade).
# --prev: install the previous version instead (see below).
set -euo pipefail

dir="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/linux-wallpaperengine"
repo="$dir/repo"
build="$dir/build"
packages="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/packages"

# --prev: only install the version before the installed one from $packages
# (no download, no build); the next normal run upgrades again
if [[ ${1:-} == --prev ]]; then
    pkg=linux-wallpaperengine-git
    installed="$(pacman -Q "$pkg" 2>/dev/null | cut -d' ' -f2 || true)"
    if [[ -z $installed ]]; then
        echo "$pkg is not installed" >&2
        exit 1
    fi
    prev=""
    prevver=""
    for file in "$packages/$pkg"-*.pkg.tar.*; do
        [[ -e $file && $file != *.sig ]] || continue
        # <pkg>-<pkgver>-<pkgrel>-<arch>.pkg.tar.*; exactly this package, not e.g. <pkg>-bin
        base="$(basename "$file")"
        base="${base%-*.pkg.tar.*}"
        ver="${base#"$pkg"-}"
        [[ $base == "$pkg-$ver" && $ver == *-* && ${ver%-*} != *-* ]] || continue
        if (($(vercmp "$ver" "$installed") < 0)) && { [[ -z $prevver ]] || (($(vercmp "$ver" "$prevver") > 0)); }; then
            prev="$file"
            prevver="$ver"
        fi
    done
    if [[ -z $prev ]]; then
        echo "$pkg: no version older than $installed in $packages" >&2
        exit 1
    fi
    sudo pacman -U "$prev"
    echo "$pkg: installed $prevver (was $installed)"
    exit 0
fi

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

mkdir -p "$build" "$packages"
cp "$repo/packaging/archlinux/PKGBUILD" "$build/PKGBUILD"
(cd "$build" && PKGDEST="$packages" makepkg -si --force)
