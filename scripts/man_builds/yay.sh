#!/usr/bin/env bash
# Builds and installs yay (AUR helper) from the AUR.
# Install and update: the source stays in ~/.cache/man_builds and is pulled again;
# the build is skipped when the installed version is already the newest.
# Built packages go to ~/.cache/man_builds/packages (update_man_builds.sh keeps the
# newest two versions of each, so the previous one is there for a downgrade).
# --prev: install the previous version instead (see below).
set -euo pipefail

src="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/yay"
packages="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/packages"

# --prev: only install the version before the installed one from $packages
# (no download, no build); the next normal run upgrades again
if [[ ${1:-} == --prev ]]; then
    pkg=yay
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

if [[ -d "$src/.git" ]]; then
    git -C "$src" pull --ff-only
else
    git clone https://aur.archlinux.org/yay.git "$src"
fi

latest="$(awk -F' = ' '$1 ~ /pkgver/ {v=$2} $1 ~ /pkgrel/ {r=$2} END {print v "-" r}' "$src/.SRCINFO")"
if [[ "$(pacman -Q yay 2>/dev/null | cut -d' ' -f2)" == "$latest" ]]; then
    echo "yay $latest is already installed"
    exit 0
fi

mkdir -p "$packages"
(cd "$src" && PKGDEST="$packages" makepkg -si --force)
