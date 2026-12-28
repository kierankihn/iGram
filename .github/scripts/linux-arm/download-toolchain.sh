#!/bin/bash
set -euo pipefail

CACHE="${1:?pass the toolchain cache directory}"
RELEASE="https://github.com/owngoal-dev/xcodebuild-linux-action-arm64/releases/download/toolchain-xcode-27.3"

mkdir -p "$CACHE"
download() {
    curl -fsSL --retry 5 --retry-all-errors -o "$CACHE/$2.tar.zst" "$RELEASE/$1"
    printf '%s  %s\n' "$2" "$CACHE/$2.tar.zst" | sha256sum --check -
}
download xcode-27.3-trimmed.tar.zst "${TOOLCHAIN_SHA256:?}"
download xcode-27.3-metal.tar.zst "${TOOLCHAIN_EXTRAS_SHA256:?}"
