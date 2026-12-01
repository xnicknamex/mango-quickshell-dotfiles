#!/usr/bin/env bash
# Builds and installs spotify-adblock (https://github.com/abba23/spotify-adblock) as a
# pacman package from its newest commit, with the PKGBUILD below:
# /usr/lib/spotify-adblock.so (loaded by spotify-launcher.conf) and
# /etc/spotify-adblock/config.toml (kept on updates, new versions come as .pacnew).
# Install and update: in ~/.cache/man_builds/spotify-adblock, repo/ is the pulled clone,
# build/ is makepkg's folder. The build is skipped when the installed version is the
# current commit and the PKGBUILD did not change.
# Built packages go to ~/.cache/man_builds/packages (update_man_builds.sh keeps the
# newest two versions of each, so the previous one is there for a downgrade).
# --prev: install the previous version instead (see below).
set -euo pipefail

dir="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/spotify-adblock"
repo="$dir/repo"
build="$dir/build"
packages="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/packages"

# --prev: only install the version before the installed one from $packages
# (no download, no build); the next normal run upgrades again
if [[ ${1:-} == --prev ]]; then
    pkg=spotify-adblock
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

# Like the AUR's spotify-adblock-git, without the AUR spotify client and its .desktop
# file; builds from the local clone (../repo next to the PKGBUILD)
pkgbuild="$(cat <<'EOF'
pkgname=spotify-adblock
pkgver=0
pkgrel=1
pkgdesc='Adblocker for Spotify (LD_PRELOAD library)'
arch=(x86_64)
url=https://github.com/abba23/spotify-adblock
license=(GPL-3.0-only)
makedepends=(git rust)
backup=(etc/spotify-adblock/config.toml)
# The Makefile strips it already
options=(!strip)
source=("spotify-adblock::git+file://${startdir%/*}/repo")
sha256sums=(SKIP)

pkgver() {
    cd spotify-adblock
    git describe --long --tags | sed 's/^v//;s/\([^-]*-g\)/r\1/;s/-/./g'
}

build() {
    cd spotify-adblock
    make
}

package() {
    cd spotify-adblock
    make PREFIX=/usr DESTDIR="$pkgdir" install
}
EOF
)"

# Old layout: the clone directly in $dir
if [[ -d "$dir/.git" ]]; then
    rm -rf "$dir"
fi

if [[ -d "$repo/.git" ]]; then
    git -C "$repo" pull --ff-only
else
    git clone https://github.com/abba23/spotify-adblock.git "$repo"
fi

# Installed version, e.g. 1.1.1.r3.g0f18736-1: the commit is the last field after "g"
installed="$(pacman -Q spotify-adblock 2>/dev/null | cut -d' ' -f2 || true)"
hash="${installed%-*}"
hash="${hash##*.g}"
current="$(git -C "$repo" rev-parse HEAD)"

# makepkg writes the computed pkgver into its copy, so compare without that line
if [[ -n $installed && -n $hash && $current == "$hash"* && -f $build/PKGBUILD ]] \
    && [[ "$(grep -v '^pkgver=' "$build/PKGBUILD")" == "$(grep -v '^pkgver=' <<<"$pkgbuild")" ]]; then
    echo "spotify-adblock $installed is already the newest"
    exit 0
fi

# Files of the former "make install", unknown to pacman: they would block the package
if [[ -e /usr/local/lib/spotify-adblock.so ]] && ! pacman -Qo /usr/local/lib/spotify-adblock.so &>/dev/null; then
    sudo rm /usr/local/lib/spotify-adblock.so
fi
config=/etc/spotify-adblock/config.toml
if [[ -e $config ]] && ! pacman -Qo "$config" &>/dev/null; then
    sudo mv "$config" "$config.old"
    echo "Moved the old $config to $config.old (copy your changes back if you had any)."
fi

mkdir -p "$build" "$packages"
printf '%s\n' "$pkgbuild" >"$build/PKGBUILD"
(cd "$build" && PKGDEST="$packages" makepkg -si --force)
