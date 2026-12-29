#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CONFIGURATION="${CONFIGURATION:-Debug}"

arguments=(
    build
    -workspace Telegram-Mac.xcworkspace
    -scheme Telegram
    -configuration "$CONFIGURATION"
    -destination "platform=macOS,arch=$(uname -m)"
    -skipPackagePluginValidation
    -skipMacroValidation
    -showBuildTimingSummary
)
if [ -n "${DERIVED_DATA_PATH:-}" ]; then
    arguments+=(-derivedDataPath "$DERIVED_DATA_PATH")
fi
if [ "$CONFIGURATION" = Release ]; then
    arguments+=(-xcconfig buildbox/swift-optimization.xcconfig COMPILER_INDEX_STORE_ENABLE=NO SWIFT_COMPILATION_MODE=wholemodule)
fi

sign_identity="${IGRAM_SIGN_IDENTITY:--}"
local_config="$ROOT/Telegram-Mac/Local.xcconfig"
if [ -z "${IGRAM_SIGN_IDENTITY:-}" ] && [ -f "$local_config" ]; then
    configured_identity="$(sed -n 's/^[[:space:]]*IGRAM_SIGN_IDENTITY[[:space:]]*=[[:space:]]*\(.*[^[:space:]]\)[[:space:]]*$/\1/p' "$local_config" | tail -1)"
    if [ -n "$configured_identity" ]; then
        sign_identity="$configured_identity"
    fi
fi
echo "Signing identity: $sign_identity"

development_team=
if [ "$sign_identity" != - ]; then
    development_team="$(security find-certificate -c "$sign_identity" -p 2>/dev/null | openssl x509 -noout -subject -nameopt multiline 2>/dev/null | sed -n 's/^[[:space:]]*organizationalUnitName[[:space:]]*=[[:space:]]*//p' | head -1)"
fi

arguments+=(
    "CODE_SIGN_IDENTITY=$sign_identity"
    CODE_SIGN_STYLE=Manual
    "DEVELOPMENT_TEAM=$development_team"
    PROVISIONING_PROFILE_SPECIFIER=
)

xcode_major="$(xcodebuild -version | awk 'NR == 1 { split($2, version, "."); print version[1] }')"
if [ "$xcode_major" -ge 27 ]; then
    arguments+=(MACOSX_DEPLOYMENT_TARGET=12.0)
fi

if [ -n "${COMPILATION_CACHE_PATH:-}" ]; then
    mkdir -p "$COMPILATION_CACHE_PATH"
    arguments+=(
        COMPILATION_CACHE_ENABLE_CACHING=YES
        COMPILATION_CACHE_ENABLE_DIAGNOSTIC_REMARKS=YES
        "COMPILATION_CACHE_CAS_PATH=$COMPILATION_CACHE_PATH"
    )
else
    arguments+=(COMPILATION_CACHE_ENABLE_CACHING=NO)
fi

cd "$ROOT"
python3 "$ROOT/scripts/prepare-lean-sync-core.py"
xcodebuild "${arguments[@]}" "$@"
