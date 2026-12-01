#!/usr/bin/env bash
# Installs Vesktop (https://github.com/Vencord/Vesktop) from its latest GitHub release as
# a pacman package with the PKGBUILD below: the prebuilt Linux tar.gz in /opt/vesktop,
# the start script /usr/bin/vesktop, vesktop.desktop and the icon. Replaces vesktop-bin
# (AUR). Settings in ~/.config/vesktop are not touched.
# Install and update: built in ~/.cache/man_builds/vesktop (only the newest download is
# kept); skipped if the latest version is installed. makepkg checks the download
# against the SHA-256 that GitHub lists for it.
# Built packages go to ~/.cache/man_builds/packages (update_man_builds.sh keeps the
# newest two versions of each, so the previous one is there for a downgrade).
# --prev: install the previous version instead (see below).
set -euo pipefail

dir="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/vesktop"
api="https://api.github.com/repos/Vencord/Vesktop/releases/latest"
packages="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/packages"

# --prev: only install the version before the installed one from $packages
# (no download, no build); the next normal run upgrades again
if [[ ${1:-} == --prev ]]; then
    pkg=vesktop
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

if [[ "$(uname -m)" != x86_64 ]]; then
    echo "Unsupported architecture" >&2
    exit 1
fi

release="$(curl -fsSL "$api")"
tag="$(jq -r .tag_name <<<"$release")"
version="${tag#v}"

installed="$(pacman -Q vesktop 2>/dev/null | awk '{print $2}' || true)"
if [[ "$installed" == "$version"-* ]]; then
    echo "Vesktop $version is already installed"
    exit 0
fi

sha="$(jq -r --arg n "vesktop-$version.tar.gz" '.assets[] | select(.name == $n) | .digest // empty' <<<"$release")"
sha="${sha#sha256:}"
if [[ -z "$sha" ]]; then
    echo "vesktop-$version.tar.gz or its checksum is missing in release $tag" >&2
    exit 1
fi

# Like the AUR's vesktop-bin (by the Vesktop developer), x86_64 only, without its
# flags files in the start script; the release has no checksum for the icon
pkgbuild="$(cat <<'EOF'
pkgname=vesktop
pkgver=@VERSION@
pkgrel=1
pkgdesc='Discord client with Vencord pre-installed (prebuilt GitHub release)'
arch=(x86_64)
url=https://github.com/Vencord/Vesktop
license=(GPL-3.0-or-later)
depends=(alsa-lib gtk3 nss)
optdepends=('libnotify: notifications'
            'xdg-utils: open links and files')
conflicts=(vesktop-bin)
noextract=("vesktop-$pkgver.tar.gz")
source=("$url/releases/download/v$pkgver/vesktop-$pkgver.tar.gz"
        "vesktop-$pkgver.svg::$url/raw/refs/tags/v$pkgver/build/icon.svg")
sha256sums=('@SHA@'
            'SKIP')

package() {
    install -d "$pkgdir/opt/vesktop" "$pkgdir/usr/bin"
    # Without app-update.yml, so Vesktop does not try to update itself
    tar -xf "vesktop-$pkgver.tar.gz" -C "$pkgdir/opt/vesktop" --strip-components=1 --exclude='*app-update.yml'
    printf '#!/bin/sh\nexec /opt/vesktop/vesktop "$@"\n' >"$pkgdir/usr/bin/vesktop"
    chmod 755 "$pkgdir/usr/bin/vesktop"
    install -Dm644 "vesktop-$pkgver.svg" "$pkgdir/usr/share/icons/hicolor/scalable/apps/vesktop.svg"
    install -d "$pkgdir/usr/share/applications"
    printf '%s\n' \
        '[Desktop Entry]' \
        'Name=Vesktop' \
        'GenericName=Internet Messenger' \
        'Comment=Discord client with Vencord pre-installed' \
        'Exec=vesktop %U' \
        'Icon=vesktop' \
        'StartupWMClass=vesktop' \
        'Terminal=false' \
        'Type=Application' \
        'Categories=Network;' \
        'Keywords=discord;vencord;electron;chat;' \
        'MimeType=x-scheme-handler/discord;' \
        >"$pkgdir/usr/share/applications/vesktop.desktop"
}
EOF
)"
pkgbuild="${pkgbuild//@VERSION@/$version}"
pkgbuild="${pkgbuild//@SHA@/$sha}"

mkdir -p "$dir" "$packages"
printf '%s\n' "$pkgbuild" >"$dir/PKGBUILD"
(cd "$dir" && PKGDEST="$packages" makepkg -si --force)

# Keep only the newest version's downloads
find "$dir" -maxdepth 1 -type f \( -name 'vesktop-*.tar.gz' -o -name 'vesktop-*.svg' \) \
    ! -name "vesktop-$version.tar.gz" ! -name "vesktop-$version.svg" -delete
