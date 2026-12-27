#!/bin/bash
set -uo pipefail

. "$(dirname "$0")/guest-environment.sh"
LOG=/work/logs/packages.log
ATTEMPTS="${1:-4}"
mkdir -p /work/logs
: > "$LOG"

for attempt in $(seq 1 "$ATTEMPTS"); do
    started="$(date +%s)"
    first_line="$(($(wc -l < "$LOG") + 1))"
    xcodebuild -resolvePackageDependencies -workspace Telegram-Mac.xcworkspace -scheme Telegram \
        -derivedDataPath "$DERIVED_DATA_PATH" -skipPackagePluginValidation -skipMacroValidation >> "$LOG" 2>&1
    status=$?
    echo "attempt $attempt took $(($(date +%s) - started))s and exited with $status"
    if [ "$status" -eq 0 ]; then
        du -sh "$HOME/Library/Caches/org.swift.swiftpm" 2>/dev/null || true
        exit 0
    fi
    tail -n "+$first_line" "$LOG" | grep -E '\(null\)|error:|does not contain|Resource temporarily' | cut -c1-240 | sort -u | head -30
done
exit 1
