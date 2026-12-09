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
    arguments+=(-xcconfig buildbox/swift-optimization.xcconfig COMPILER_INDEX_STORE_ENABLE=NO)
fi

arguments+=(
    CODE_SIGN_IDENTITY=-
    CODE_SIGN_STYLE=Manual
    DEVELOPMENT_TEAM=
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
xcodebuild "${arguments[@]}"
