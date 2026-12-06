#!/bin/bash
# Print / Ctrl+Print: screenshot of the focused output.
#   screenshot.sh clip   >> clipboard
#   screenshot.sh file   >> ~/Pictures/Screenshots (xdg PICTURES) and clipboard
set -u
out=$(mmsg get all-monitors | jq -r '.monitors[] | select(.active).name')
case "${1:-clip}" in
    clip) grim -o "$out" - | wl-copy ;;
    file)
        d="$(xdg-user-dir PICTURES)/Screenshots"
        f="$d/Screenshot_$(date +%Y-%m-%d_%H.%M.%S).png"
        mkdir -p "$d" && grim -o "$out" "$f" && wl-copy < "$f"
        ;;
    *) echo "usage: $0 clip|file" >&2; exit 2 ;;
esac
