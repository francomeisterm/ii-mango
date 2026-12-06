#!/bin/bash

INTERVAL=2
TOTAL_DURATION=30
SOURCE_TYPE="monitor"  # monitor | input
FIFO=$(mktemp -u /tmp/songrec_out_XXXXXX)

while getopts "i:t:s:" opt; do
  case $opt in
    i) INTERVAL=$OPTARG ;;
    t) TOTAL_DURATION=$OPTARG ;;
    s) SOURCE_TYPE=$OPTARG ;;
    *) exit 1 ;;
  esac
done

if ! command -v songrec >/dev/null 2>&1; then
    exit 1
fi

if [ "$SOURCE_TYPE" = "monitor" ]; then
    AUDIO_DEVICE=$(pactl get-default-sink).monitor
elif [ "$SOURCE_TYPE" = "input" ]; then
    AUDIO_DEVICE=$(pactl info | grep "Default Source:" | awk '{print $3}' || true)
else
    echo "Invalid source type"
    exit 1
fi

# Exact name match (a regex grep let "a.b" match "axb" and partial names)
if [ -z "$AUDIO_DEVICE" ] || ! pactl list short sources | awk -v d="$AUDIO_DEVICE" '$2 == d { f = 1 } END { exit !f }'; then
    exit 1
fi

mkfifo "$FIFO"

cleanup() {
    [ -n "${TIMER_PID:-}" ] && { pkill -P "$TIMER_PID" 2>/dev/null; kill "$TIMER_PID" 2>/dev/null; } || true
    kill "$SONGREC_PID" 2>/dev/null || true
    wait "$SONGREC_PID" 2>/dev/null
    rm -f "$FIFO"
}
trap cleanup EXIT

# On PipeWire, songrec (0.8.x, CPAL PipeWire backend) ignores --audio-device for the actual
# stream and records from the default source: the mic, or EasyEffects' mic chain. It then
# "listens" to the room and never matches. PIPEWIRE_NODE pins the stream to the device.
PIPEWIRE_NODE="$AUDIO_DEVICE" \
songrec listen --audio-device "$AUDIO_DEVICE" --request-interval "$INTERVAL" --json --disable-mpris > "$FIFO" &
SONGREC_PID=$!

# The timer must not hold our stdout: the shell reads it to EOF, so an inherited copy kept
# a match from showing until the full timeout ran out.
( sleep "$TOTAL_DURATION" && kill "$SONGREC_PID" 2>/dev/null ) >/dev/null 2>&1 &
TIMER_PID=$!

while IFS= read -r line; do
    # songrec 0.8 prints compact JSON ("matches":[{...), older versions "matches": [.
    # Require a non-empty list so a no-match line is never taken for a song.
    if echo "$line" | grep -q '"matches": *\[ *{'; then
        echo "$line"
        exit 0
    fi
done < "$FIFO"

exit 0
