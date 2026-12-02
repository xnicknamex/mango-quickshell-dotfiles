#!/usr/bin/env bash
# Installs Surge (https://github.com/SurgeDM/Surge), the download manager, from its latest
# GitHub release as a pacman package with the PKGBUILD below: the prebuilt static binary
# /usr/bin/surge and its license. Settings and state in ~/.config/surge and
# ~/.local/state/surge are not touched; the user service is set up by install.sh.
# Install and update: built in ~/.cache/man_builds/surge (only the newest download is
# kept); skipped if the latest version is installed. makepkg checks the download
# against the SHA-256 that GitHub lists for it. A running user service is restarted
# afterwards, so it uses the new binary.
# Built packages go to ~/.cache/man_builds/packages (update_man_builds.sh keeps the
# newest two versions of each, so the previous one is there for a downgrade).
# --prev: install the previous version instead (see below).
set -euo pipefail

dir="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/surge"
api="https://api.github.com/repos/SurgeDM/Surge/releases/latest"
packages="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/packages"

# --prev: only install the version before the installed one from $packages
# (no download, no build); the next normal run upgrades again
if [[ ${1:-} == --prev ]]; then
    pkg=surge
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
    systemctl --user try-restart surge.service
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

installed="$(pacman -Q surge 2>/dev/null | awk '{print $2}' || true)"
if [[ "$installed" == "$version"-* ]]; then
    echo "Surge $version is already installed"
    exit 0
fi

sha="$(jq -r --arg n "Surge_${version}_linux_amd64.tar.gz" '.assets[] | select(.name == $n) | .digest // empty' <<<"$release")"
sha="${sha#sha256:}"
if [[ -z "$sha" ]]; then
    echo "Surge_${version}_linux_amd64.tar.gz or its checksum is missing in release $tag" >&2
    exit 1
fi

# x86_64 only; the archive holds the binary, LICENSE and README.md at its top level
pkgbuild="$(cat <<'EOF'
pkgname=surge
pkgver=@VERSION@
pkgrel=1
pkgdesc='Fast TUI download manager (prebuilt GitHub release)'
arch=(x86_64)
url=https://github.com/SurgeDM/Surge
license=(MIT)
conflicts=(surge-bin)
source=("$url/releases/download/v$pkgver/Surge_${pkgver}_linux_amd64.tar.gz")
sha256sums=('@SHA@')

package() {
    install -Dm755 surge "$pkgdir/usr/bin/surge"
    install -Dm644 LICENSE "$pkgdir/usr/share/licenses/surge/LICENSE"
}
EOF
)"
pkgbuild="${pkgbuild//@VERSION@/$version}"
pkgbuild="${pkgbuild//@SHA@/$sha}"

mkdir -p "$dir" "$packages"
printf '%s\n' "$pkgbuild" >"$dir/PKGBUILD"
(cd "$dir" && PKGDEST="$packages" makepkg -si --force)

# Keep only the newest version's download
find "$dir" -maxdepth 1 -type f -name 'Surge_*_linux_amd64.tar.gz' \
    ! -name "Surge_${version}_linux_amd64.tar.gz" -delete

systemctl --user try-restart surge.service
