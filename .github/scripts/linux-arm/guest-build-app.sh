#!/bin/bash
set -euo pipefail

. "$(dirname "$0")/guest-environment.sh"
export CONFIGURATION="${1:-Debug}"
LOG=/work/logs/xcodebuild.log
OUTPUT=/work/workspace/output
mkdir -p /work/logs "$OUTPUT"
: > "$LOG"
defaults write com.apple.dt.Xcode IDEBuildingContinueBuildingAfterErrors -bool YES || true
git config --global status.showUntrackedFiles no
git config --global diff.ignoreSubmodules all
SPEECH="$DERIVED_DATA_PATH/Build/Intermediates.noindex/Telegram.build/$CONFIGURATION/Telegram.build/DerivedSources/on-device-speech"
mkdir -p "$SPEECH"
cp core-xprojects/on-device-speech/build/libtelegram_speech.a core-xprojects/on-device-speech/build/stamp "$SPEECH/"

report_progress() {
    while sleep 60; do
        printf '%s  %s log lines, %s modules, last: %s\n' "$(date +%H:%M:%S)" "$(wc -l < "$LOG" | tr -d ' ')" \
            "$(grep -cE '^(SwiftEmitModule|EmitSwiftModule) ' "$LOG" || true)" \
            "$(grep -E '^[A-Z][A-Za-z]+ ' "$LOG" | tail -1 | cut -c1-140)"
    done
}
report_progress &
progress=$!
trap 'kill "$progress" 2>/dev/null || true' EXIT

build() {
    local attempt first_line crash
    for attempt in 1 2 3; do
        first_line="$(($(wc -l < "$LOG") + 1))"
        if bash .github/scripts/build-app.sh "ARCHS=$TELEGRAM_FRAMEWORK_ARCHS" DEBUG_INFORMATION_FORMAT=dwarf \
            'OTHER_SWIFT_FLAGS=$(inherited) -Xfrontend -no-parallel-scan' >> "$LOG" 2>&1; then
            return 0
        fi
        crash="$(tail -n "+$first_line" "$LOG" | grep -oE 'The Xcode build system has crashed|Could not resolve package dependencies|Manifest compilation failed with exit status signalled.*' | sort -u || true)"
        if [ -z "$crash" ]; then
            return 1
        fi
        echo "Attempt $attempt: $crash"
        tail -n "+$first_line" "$LOG" | grep -E '\(null\)|error:|does not contain|Resource temporarily' | cut -c1-240 | sort -u | head -30 || true
    done
    return 1
}

if ! build; then
    grep -E '(^|[ :])(fatal )?error:|\*\* BUILD FAILED|Killed|No space left' "$LOG" | sort -u | head -120 || true
    tail -80 "$LOG"
    exit 1
fi

grep -E '\*\* BUILD SUCCEEDED' "$LOG"
sed -n '/^Build Timing Summary/,$p' "$LOG" | head -30
APP="$DERIVED_DATA_PATH/Build/Products/$CONFIGURATION/iGram.app"
codesign --verify --deep --strict "$APP"
lipo -archs "$APP/Contents/MacOS/iGram"
ditto -c -k --keepParent "$APP" "$OUTPUT/iGram-$CONFIGURATION.zip"
ls -lh "$OUTPUT"
