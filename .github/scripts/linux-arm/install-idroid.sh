#!/bin/bash
set -euo pipefail

WORK="${1:?pass the iDroid work directory}"
ACTION="${2:?pass the directory for the setup scripts of xcodebuild-linux-action-arm64}"
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
ACTION_COMMIT=0e217dab9b4aa8656b2f12c4d65c9d89686805cb
export TOOLCHAIN_SHA256=c04a30720cd197c880d288b67346fccc023b634e8106d0053c4f115c22db745d
export TOOLCHAIN_EXTRAS_SHA256=d3fcf4389ee0edd6821f0884a521d584800cf27ec87fbd7c8c39c7f52e9a3576
export TOOLCHAIN_CACHE_DIR=/tmp/xcode-toolchain

mkdir -p "$ACTION"
git -C "$ACTION" init --quiet
git -C "$ACTION" fetch --quiet --depth 1 https://github.com/owngoal-dev/xcodebuild-linux-action-arm64.git "$ACTION_COMMIT"
git -C "$ACTION" checkout --quiet --detach FETCH_HEAD
chmod +x "$ACTION"/scripts/*.sh "$ACTION"/scripts/*.py "$ACTION"/patches/*.py

"$SCRIPTS/stage-idroid.sh" "$WORK"
"$SCRIPTS/background.sh" start macos python3 -I "$ACTION/scripts/fetch-macos-firmware.py" --out "$WORK/firmware"
"$SCRIPTS/background.sh" start xcode "$SCRIPTS/download-toolchain.sh" "$TOOLCHAIN_CACHE_DIR"
"$SCRIPTS/background.sh" start lean "$SCRIPTS/stage-lean.sh" "$WORK/lean"
"$SCRIPTS/background.sh" start idroid "$SCRIPTS/build-idroid.sh" "$WORK"
for task in macos xcode lean idroid; do
    "$SCRIPTS/background.sh" wait "$task"
done

"$ACTION/scripts/setup-idroid-macos.sh" "$WORK"
"$ACTION/scripts/fetch-toolchain.sh" "$WORK/root" "$WORK/build-ikernel/ikernel"
"$ACTION/scripts/setup-guest-network.sh" "$WORK"
mkdir -p "$WORK/root/private/var/root/Library/Caches/TelegramBuild"
mv "$WORK/lean" "$WORK/root/private/var/root/Library/Caches/TelegramBuild/Lean"
