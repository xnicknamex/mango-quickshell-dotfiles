#!/usr/bin/env bash
# Removes the wallpaper of one monitor (mango's background color shows):
#   none.sh <monitor>
# Ends swaybg and linux-wallpaperengine on that monitor (one process per monitor, see
# swaybg.sh and wallpaperengine.sh).
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: $(basename "$0") <monitor>" >&2
    exit 1
fi

monitor="$1"

# Monitor name as a literal in the process patterns
pattern="$(printf '%s' "$monitor" | sed 's/[][\.*^$+?(){}|]/\\&/g')"

# Started as ./linux-wallpaperengine by the AUR start script
pkill -f -- "(^|/)linux-wallpaperengine .*--screen-root $pattern( |$)" || true
pkill -f -- "^swaybg -o $pattern " || true
