#!/usr/bin/env bash
# Sets an image from wallpaper/swaybg/ as the wallpaper of one monitor:
#   swaybg.sh [--start] <monitor> [image file name]     e.g. swaybg.sh eDP-1 mountains.jpg
# Without an image: a random one (.jpg, .jpeg, .png), not the one already shown if
# there is another. --start (Quickshell at login and when a monitor is added): does
# nothing if swaybg already runs on the monitor, so a Quickshell reload keeps it.
# Stops linux-wallpaperengine on that monitor first (one process per monitor,
# recognized by its "--screen-root <monitor>"). One swaybg process per monitor: the new
# one starts before the old one ends, so the plain background never shows in between.
set -euo pipefail

start=""
if [[ ${1:-} == --start ]]; then
    start=1
    shift
fi
if [[ $# -lt 1 || $# -gt 2 ]]; then
    echo "Usage: $(basename "$0") [--start] <monitor> [image file name in wallpaper/swaybg/]" >&2
    exit 1
fi

monitor="$1"
name="${2:-}"
dir="$(cd "$(dirname "$0")/../swaybg" && pwd)"

if mmsg get monitor "$monitor" | grep -q '"error"'; then
    echo "Unknown monitor \"$monitor\"." >&2
    exit 1
fi

# Monitor name as a literal in the process patterns
pattern="$(printf '%s' "$monitor" | sed 's/[][\.*^$+?(){}|]/\\&/g')"
running="$(pgrep -af -- "^swaybg -o $pattern " || true)"

if [[ -n $start && -n $running ]]; then
    exit 0
fi

if [[ -z $name ]]; then
    mapfile -t images < <(find "$dir" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) -printf '%f\n')
    if [[ ${#images[@]} -eq 0 ]]; then
        echo "No images in wallpaper/swaybg/." >&2
        exit 1
    fi
    # The image shown now: the rest of its command line after " -i "
    current="$(basename "${running#* -i }" 2>/dev/null || true)"
    if [[ -n $running && ${#images[@]} -gt 1 ]]; then
        mapfile -t images < <(printf '%s\n' "${images[@]}" | grep -vxF -- "$current")
    fi
    name="$(printf '%s\n' "${images[@]}" | shuf -n 1)"
fi

image="$dir/$name"
if [[ $name == */* || ! -f $image ]]; then
    echo "No image \"$name\" in wallpaper/swaybg/." >&2
    exit 1
fi

# Started as ./linux-wallpaperengine by the AUR start script
pkill -f -- "(^|/)linux-wallpaperengine .*--screen-root $pattern( |$)" || true

old="$(pgrep -f -- "^swaybg -o $pattern " || true)"
setsid -f swaybg -o "$monitor" -i "$image" >/dev/null 2>&1
if [[ -n $old ]]; then
    # Let the new one draw before the old one goes away
    sleep 0.3
    kill $old 2>/dev/null || true
fi
