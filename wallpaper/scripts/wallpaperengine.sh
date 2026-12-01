#!/usr/bin/env bash
# Sets a wallpaper from wallpaper/wallpaperengine/projects/ on one monitor with
# linux-wallpaperengine:
#   wallpaperengine.sh [--start] <monitor> [wallpaper folder name]     e.g. wallpaperengine.sh eDP-1 ocean
# Without a folder: a random one (with project.json), not the one already shown if there
# is another. --start (Quickshell at login and when a monitor is added): does nothing if
# linux-wallpaperengine already runs on the monitor, so a Quickshell reload keeps it.
# Options come from linux-wallpaperengine.conf in the wallpaper folder (optional): one
# linux-wallpaperengine option per line ("--scaling fill"), # starts a comment line.
# The assets come from wallpaper/wallpaperengine/assets/.
# One linux-wallpaperengine process per monitor (recognized by its "--screen-root
# <monitor>"); it replaces the monitor's swaybg or previous wallpaper once it had a
# moment to draw, so the plain background never shows in between.
set -euo pipefail

start=""
if [[ ${1:-} == --start ]]; then
    start=1
    shift
fi
if [[ $# -lt 1 || $# -gt 2 ]]; then
    echo "Usage: $(basename "$0") [--start] <monitor> [wallpaper folder name in wallpaper/wallpaperengine/projects/]" >&2
    exit 1
fi

monitor="$1"
name="${2:-}"
base="$(cd "$(dirname "$0")/../wallpaperengine" && pwd)"

if mmsg get monitor "$monitor" | grep -q '"error"'; then
    echo "Unknown monitor \"$monitor\"." >&2
    exit 1
fi

# Monitor name as a literal in the process patterns
pattern="$(printf '%s' "$monitor" | sed 's/[][\.*^$+?(){}|]/\\&/g')"
# Started as ./linux-wallpaperengine by the AUR start script
running="$(pgrep -af -- "(^|/)linux-wallpaperengine .*--screen-root $pattern( |$)" || true)"

if [[ -n $start && -n $running ]]; then
    exit 0
fi

if [[ -z $name ]]; then
    mapfile -t projects < <(find "$base/projects" -mindepth 2 -maxdepth 2 -name project.json -printf '%h\n' | xargs -r -d '\n' -n 1 basename)
    if [[ ${#projects[@]} -eq 0 ]]; then
        echo "No wallpapers in wallpaper/wallpaperengine/projects/." >&2
        exit 1
    fi
    # The wallpaper shown now: the rest of its command line after " --bg "
    current="$(basename "${running#* --bg }" 2>/dev/null || true)"
    if [[ -n $running && ${#projects[@]} -gt 1 ]]; then
        mapfile -t projects < <(printf '%s\n' "${projects[@]}" | grep -vxF -- "$current")
    fi
    name="$(printf '%s\n' "${projects[@]}" | shuf -n 1)"
fi

project="$base/projects/$name"
conf="$project/linux-wallpaperengine.conf"
if [[ $name == */* || ! -f $project/project.json ]]; then
    echo "No wallpaper \"$name\" in wallpaper/wallpaperengine/projects/ (folder with project.json)." >&2
    exit 1
fi

# Options from the config file: option, then the rest of the line as one value
options=()
if [[ -f $conf ]]; then
    while read -r option value || [[ -n $option ]]; do
        [[ -z $option || $option == \#* ]] && continue
        case "$option" in
            --screen-root | --screen-span | --bg | --assets-dir | --window | --screenshot)
                echo "$conf: $option is set by this script." >&2
                exit 1
                ;;
            --*) ;;
            *)
                echo "$conf: \"$option\" is not an option (they start with --)." >&2
                exit 1
                ;;
        esac
        options+=("$option")
        [[ -n $value ]] && options+=("$value")
    done <"$conf"
fi

old="$(pgrep -f -- "(^|/)linux-wallpaperengine .*--screen-root $pattern( |$)" || true)
$(pgrep -f -- "^swaybg -o $pattern " || true)"
setsid -f linux-wallpaperengine --assets-dir "$base/assets" "${options[@]}" \
    --screen-root "$monitor" --bg "$project" >/dev/null 2>&1
old="$(echo "$old" | sed '/^$/d')"
if [[ -n $old ]]; then
    # Let the new one load and draw before the old one goes away
    sleep 1
    kill $old 2>/dev/null || true
fi
