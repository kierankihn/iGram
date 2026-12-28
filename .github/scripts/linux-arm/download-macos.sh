#!/bin/bash
set -euo pipefail

FIRMWARE="${1:?pass the firmware directory}"
COMMIT=0e217dab9b4aa8656b2f12c4d65c9d89686805cb
CHECKSUM=7bc56c2b244dc41f499f608341729a8c75a854b67e7d4c0928a95feccaf665af

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
curl -fsSL --retry 5 --retry-all-errors -o "$work/fetch.py" \
    "https://raw.githubusercontent.com/owngoal-dev/xcodebuild-linux-action-arm64/$COMMIT/scripts/fetch-macos-firmware.py"
printf '%s  %s\n' "$CHECKSUM" "$work/fetch.py" | sha256sum --check -
python3 -I "$work/fetch.py" --out "$FIRMWARE"
