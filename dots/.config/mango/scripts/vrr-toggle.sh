#!/bin/bash
# Super+F12: VRR for fullscreen windows on/off (scroll's `output DP-1 adaptive_sync toggle`).
# config.conf sets var vrr_fs=1 and then sources the state file written here; rules.conf
# gives every window vrr_only_fullscreen:$vrr_fs. Writing the file triggers mango's
# auto_reload_config (it watches sourced files), which re-applies the window rules.
# The output follows at the next focus/fullscreen change (that's when mango re-checks VRR).
#   vrr-toggle.sh [on|off|toggle]
set -u
state="$HOME/.local/state/mango/vrr.conf"
cur=$(sed -n 's/^var=vrr_fs,\([01]\)$/\1/p' "$state" 2>/dev/null)
cur=${cur:-1}
case "${1:-toggle}" in
    on) new=1 ;;
    off) new=0 ;;
    *) new=$((1 - cur)) ;;
esac
mkdir -p "${state%/*}"
printf '# Written by ~/.config/mango/scripts/vrr-toggle.sh (Super+F12)\nvar=vrr_fs,%s\n' "$new" > "$state"
if ((new)); then msg='Adaptive Sync on (fullscreen windows)'; else msg='Adaptive Sync off'; fi
notify-send -a Mango -h string:x-canonical-private-synchronous:vrr VRR "$msg"
