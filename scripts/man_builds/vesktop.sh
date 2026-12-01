#!/usr/bin/env bash
# Installs Vesktop (https://github.com/Vencord/Vesktop) from its latest GitHub release as
# a pacman package with the PKGBUILD below: the prebuilt Linux tar.gz in /opt/vesktop,
# the start script /usr/bin/vesktop, vesktop.desktop and the icon. Replaces vesktop-bin
# (AUR). Settings in ~/.config/vesktop are not touched.
# Install and update: built in ~/.cache/man_builds/vesktop (only the newest version is
# kept); skipped if the latest version is installed. makepkg checks the download
# against the SHA-256 that GitHub lists for it.
set -euo pipefail

dir="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/vesktop"
api="https://api.github.com/repos/Vencord/Vesktop/releases/latest"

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

mkdir -p "$dir"
printf '%s\n' "$pkgbuild" >"$dir/PKGBUILD"
(cd "$dir" && makepkg -si --force)

# Keep only the newest version's files
find "$dir" -maxdepth 1 -type f \( -name 'vesktop-*.tar.gz' -o -name 'vesktop-*.svg' -o -name 'vesktop-*.pkg.tar.*' \) \
    ! -name "vesktop-$version.tar.gz" ! -name "vesktop-$version.svg" ! -name "vesktop-$version-*.pkg.tar.*" -delete
