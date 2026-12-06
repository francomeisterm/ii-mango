#!/usr/bin/env bash
# Super+I: open ii's Settings once instead of stacking a new window per press.
# Not open -> open it; open but not focused -> focus it; focused -> close it.
# mango version of ~/.config/scroll/scripts/ii-settings-toggle.sh.
title='illogical-impulse Settings'
read -r id focused < <(mmsg get all-clients | jq -r --arg t "$title" \
    'first(.clients[] | select(.title == $t) | "\(.id) \(.is_focused)") // "none false"')
if [[ $id == none ]]; then
    pgrep -f 'qs -p .*/quickshell/ii/settings\.qml' >/dev/null \
        || exec qs -p ~/.config/quickshell/ii/settings.qml
elif [[ $focused == true ]]; then
    mmsg dispatch killclient client,"$id" >/dev/null
else
    mmsg dispatch focusid client,"$id" >/dev/null
fi
