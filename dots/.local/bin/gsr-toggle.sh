#!/bin/bash
# Toggle gpu-screen-recorder: press once to start, again to stop and save.
# Delegates to ii's record.sh so the Ctrl+Alt+R bind, the sidebar Record toggle and the
# region recorder share one set of settings (~/.config/illogical-impulse/config.json,
# .screenRecord: ~/Storage/Recordings, hevc_hdr, ultra, 60 fps, qp=20, desktop audio).
# Previous standalone version: gsr-toggle.sh.bak
exec ~/.config/quickshell/ii/scripts/videos/record.sh --fullscreen --sound
