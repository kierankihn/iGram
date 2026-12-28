#!/bin/bash
set -euo pipefail

. "$(dirname "$0")/guest-environment.sh"
LOG=/work/logs/frameworks.log
mkdir -p /work/logs
: > "$LOG"

tail -n +1 -F "$LOG" 2>/dev/null | grep --line-buffered -E '^(framework-task|framework-stamp|build-timing):' &
progress=$!
trap 'kill "$progress" 2>/dev/null || true' EXIT

if ! sh scripts/configure_frameworks.sh >> "$LOG" 2>&1; then
    grep -nE '(^|[ :])(fatal )?error:|Killed|No space left' "$LOG" | head -60 || true
    tail -150 "$LOG"
    exit 1
fi
sleep 2
