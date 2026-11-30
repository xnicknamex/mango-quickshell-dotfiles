#!/usr/bin/env bash
# Sets an image from wallpaper/swaybg/ as the wallpaper of one monitor:
#   swaybg.sh <monitor> <image file name>     e.g. swaybg.sh eDP-1 mountains.jpg
# Stops linux-wallpaperengine on that monitor first (one process per monitor,
# recognized by its "--screen-root <monitor>"). One swaybg process per monitor: the new
# one starts before the old one ends, so the plain background never shows in between.
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: $(basename "$0") <monitor> <image file name in wallpaper/swaybg/>" >&2
    exit 1
fi

monitor="$1"
name="$2"
image="$(cd "$(dirname "$0")/../swaybg" && pwd)/$name"

if [[ $name == */* || ! -f $image ]]; then
    echo "No image \"$name\" in wallpaper/swaybg/." >&2
    exit 1
fi
if mmsg get monitor "$monitor" | grep -q '"error"'; then
    echo "Unknown monitor \"$monitor\"." >&2
    exit 1
fi

# Monitor name as a literal in the process patterns
pattern="$(printf '%s' "$monitor" | sed 's/[][\.*^$+?(){}|]/\\&/g')"

# Started as ./linux-wallpaperengine by the AUR start script
pkill -f -- "(^|/)linux-wallpaperengine .*--screen-root $pattern( |$)" || true

old="$(pgrep -f -- "^swaybg -o $pattern " || true)"
setsid -f swaybg -o "$monitor" -i "$image" >/dev/null 2>&1
if [[ -n $old ]]; then
    # Let the new one draw before the old one goes away
    sleep 0.3
    kill $old 2>/dev/null || true
fi
