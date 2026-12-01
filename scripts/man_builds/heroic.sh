#!/usr/bin/env bash
# Downloads and installs Heroic Games Launcher from GitHub Releases.
# Install and update: packages are cached in ~/.cache/man_builds/heroic (the
# last two versions are kept, for a downgrade); skipped if the latest version is installed.
# The download is checked against the SHA-256 that GitHub lists for the file.
# --prev: install the previous version instead (see below).
set -euo pipefail

src="${XDG_CACHE_HOME:-$HOME/.cache}/man_builds/heroic"
api="https://api.github.com/repos/Heroic-Games-Launcher/HeroicGamesLauncher/releases/latest"

case "$(uname -m)" in
    x86_64)  arch="x64" ;;
    aarch64) arch="aarch64" ;;
    *) echo "Unsupported architecture" >&2; exit 1 ;;
esac

# --prev: only install the version before the installed one from $src (no download);
# the next normal run upgrades again
if [[ ${1:-} == --prev ]]; then
    installed="$(pacman -Q heroic 2>/dev/null | awk '{print $2}' || true)"
    if [[ -z $installed ]]; then
        echo "heroic is not installed" >&2
        exit 1
    fi
    prev=""
    prevver=""
    for file in "$src"/Heroic-*-linux-"$arch".pacman; do
        [[ -e $file ]] || continue
        ver="$(basename "$file")"
        ver="${ver#Heroic-}"
        ver="${ver%-linux-"$arch".pacman}"
        # The file names have no pkgrel, compare without it
        if (($(vercmp "$ver" "${installed%-*}") < 0)) && { [[ -z $prevver ]] || (($(vercmp "$ver" "$prevver") > 0)); }; then
            prev="$file"
            prevver="$ver"
        fi
    done
    if [[ -z $prev ]]; then
        echo "heroic: no version older than $installed in $src" >&2
        exit 1
    fi
    sudo pacman -U --assume-installed http-parser --assume-installed libappindicator-gtk3 "$prev"
    echo "heroic: installed $prevver (was $installed)"
    exit 0
fi

release="$(curl -fsSL "$api")"
tag="$(jq -r .tag_name <<<"$release")"
latest="${tag#v}"

installed="$(pacman -Q heroic 2>/dev/null | awk '{print $2}' || true)"
if [[ "$installed" == "$latest"-* ]]; then
    echo "Heroic $latest is already installed"
    exit 0
fi

name="Heroic-$latest-linux-$arch.pacman"
file="$src/$name"
asset() {
    jq -r --arg n "$name" --arg f "$1" '.assets[] | select(.name == $n) | .[$f] // empty' <<<"$release"
}
url="$(asset browser_download_url)"
sha="$(asset digest)"
sha="${sha#sha256:}"
if [[ -z "$url" || -z "$sha" ]]; then
    echo "$name or its checksum is missing in release $tag" >&2
    exit 1
fi

mkdir -p "$src"
if [[ ! -f "$file" ]]; then
    curl -fL --retry 3 -o "$file.part" "$url"
    mv "$file.part" "$file"
fi

# Also checks a cached file; a bad one is deleted so the next run downloads it again
if ! sha256sum -c --quiet <<<"$sha  $file"; then
    echo "Checksum mismatch, deleted $file" >&2
    rm -f "$file"
    exit 1
fi

# Both are stale dependencies of the package (Electron does not need them) and do not exist in Arch
sudo pacman -U --assume-installed http-parser --assume-installed libappindicator-gtk3 "$file"

# Keep the last two versions (current and previous), delete older ones
ls -1v "$src"/Heroic-*-linux-"$arch".pacman | head -n -2 | xargs -r rm --
