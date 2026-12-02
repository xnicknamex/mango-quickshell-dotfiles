#!/usr/bin/env bash
# Sets up a fresh Arch installation (made with archinstall). Run as your user, it uses sudo.
# Safe to run again: everything already done is skipped.
# Lists next to this script: packages.txt (official repos), aur.txt (AUR),
# one package per line, everything after # is ignored.
# Scripts starting with "_" in this folder are only called by this script.
set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "Run as your user, not as root (makepkg and yay refuse root)." >&2
    exit 1
fi

dir="$(cd "$(dirname "$0")" && pwd)"
root="$(dirname "$dir")"

# Package names of a list file, without comments and empty lines
list() {
    sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e 's/^[[:space:]]*//' -e '/^$/d' "$1"
}

# 1. Official packages (also updates the system)
mapfile -t packages < <(list "$dir/packages.txt")
sudo pacman -Syu --needed "${packages[@]}"

# 2. Pacman hooks (pacman-hooks/ next to this script), copied so they stay root-owned;
# clear_cache.hook needs paccache from pacman-contrib (step 1)
sudo install -Dm644 -t /etc/pacman.d/hooks "$dir"/pacman-hooks/*.hook

# 3. Manually built apps (scripts/man_builds/), yay among them
"$root/scripts/update_man_builds.sh"

# 4. Surge (from step 3): API reachable only from this machine, resume downloads on
# start, then install and start the user service
surge config network.bind_host 127.0.0.1
surge config general.auto_resume true
surge service install

# 5. AUR packages
mapfile -t aur < <(list "$dir/aur.txt")
if [[ ${#aur[@]} -gt 0 ]]; then
    yay -S --needed "${aur[@]}"
fi

# 6. Services that pacman installs but does not enable
sudo systemctl enable --now NetworkManager.service bluetooth.service

# 7. Boot: archinstall's UKI without menu, previous UKI as automatic fallback
# (uki-fallback package from step 3)
uki-fallback setup
