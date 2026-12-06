#!/bin/bash
# Super+Alt+F1: virtual machine mode, like upstream's "virtual-machine" submap. The mode has
# no binds but the way out (binds.conf), so every key goes to the focused VM/RDP window.
case "${1:-}" in
    on)
        mmsg dispatch setkeymode,virtual-machine >/dev/null
        notify-send -a Mango 'Entered Virtual Machine mode' 'Keybinds disabled. Hit Super+Alt+F1 to escape'
        ;;
    off)
        mmsg dispatch setkeymode,default >/dev/null
        notify-send -a Mango 'Exited Virtual Machine mode' 'Keybinds re-enabled'
        ;;
    *) echo "usage: $0 on|off" >&2; exit 2 ;;
esac
