#!/bin/bash
set -uo pipefail

. "$(dirname "$0")/guest-environment.sh"
LOG="$(mktemp)"
PEAK="$(mktemp)"
echo 0 > "$PEAK"

while sleep 1; do
    count="$(ps ax | wc -l | tr -d ' ')"
    if [ "$count" -gt "$(cat "$PEAK")" ]; then
        echo "$count" > "$PEAK"
    fi
done &
sampler=$!
trap 'kill "$sampler" 2>/dev/null || true' EXIT

echo "processes before loading: $(ps ax | wc -l | tr -d ' ')"
started="$(date +%s)"
xcodebuild -showdestinations -workspace Telegram-Mac.xcworkspace -scheme Telegram \
    -skipPackagePluginValidation -skipMacroValidation > "$LOG" 2>&1
status=$?
echo "loading took $(($(date +%s) - started))s and exited with $status"
echo "most processes seen: $(cat "$PEAK")"
echo "failed spawns: $(grep -c 'Resource temporarily unavailable' "$LOG")"
grep -E 'error:' "$LOG" | cut -c1-240 | sort -u | head -20
tail -20 "$LOG" | cut -c1-240
exit "$status"
