#!/bin/bash
set -uo pipefail

. "$(dirname "$0")/guest-environment.sh"
WORK="$(mktemp -d)"
failures=0

check() {
    local name="$1" started
    shift
    started="$(date +%s)"
    if perl -e 'alarm shift; exec @ARGV or exit 127' 900 "$@" > "$WORK/check.log" 2>&1; then
        echo "PASS $name ($(($(date +%s) - started))s)"
    else
        echo "FAIL $name ($(($(date +%s) - started))s)"
        grep -E 'error:' "$WORK/check.log" | sort -u | head -20
        tail -40 "$WORK/check.log"
        failures=$((failures + 1))
    fi
}

mkdir "$WORK/assets"
check "xib" xcrun ibtool --errors --warnings --output-format human-readable-text --module iGram \
    --target-device mac --minimum-deployment-target 12.0 \
    --compile "$WORK/MainMenu.nib" Telegram-Mac/Base.lproj/MainMenu.xib
check "asset catalog" xcrun actool Telegram-Mac/Assets.xcassets --compile "$WORK/assets" --platform macosx \
    --minimum-deployment-target 12.0 --errors --output-format human-readable-text
check "app icon" xcrun actool Telegram-Mac/AppIcon.icon --compile "$WORK/assets" --platform macosx \
    --minimum-deployment-target 12.0 --app-icon AppIcon --output-partial-info-plist "$WORK/icon.plist" \
    --errors --output-format human-readable-text
check "metal" xcrun metal -c packages/CallVideoLayer/Sources/CallScreenShaders.metal -o "$WORK/shader.air"
check "telegram api generator" python3 scripts/prepare-telegram-api.py
check "macOS destination" xcodebuild -showdestinations -workspace Telegram-Mac.xcworkspace -scheme Telegram \
    -skipPackagePluginValidation -skipMacroValidation
cat "$WORK/check.log" | tail -15
cd packages/LoomPlugins
check "Loom build plugin" xcodebuild build -scheme LoomPlugins -destination generic/platform=macOS \
    -derivedDataPath /work/PluginDerivedData -skipPackagePluginValidation -skipMacroValidation \
    MACOSX_DEPLOYMENT_TARGET=12.0 ONLY_ACTIVE_ARCH=YES ARCHS=arm64 CODE_SIGNING_ALLOWED=NO

echo "$failures failed"
exit "$((failures > 0))"
