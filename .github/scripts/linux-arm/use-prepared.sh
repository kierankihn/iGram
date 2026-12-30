#!/bin/bash
set -euo pipefail

PREPARED="${1:?pass the directory of the prepared environment}"
WORK="${2:?pass the iDroid work directory}"
EXPECTED="$("$(dirname "$0")/setup-fingerprint.sh")"

if [ ! -e "$PREPARED/FINGERPRINT" ]; then
    echo "This machine has no prepared environment."
    exit
fi
FOUND="$(cat "$PREPARED/FINGERPRINT")"
if [ "$FOUND" != "$EXPECTED" ]; then
    echo "::warning::The machine image was prepared for setup $FOUND, but this commit needs $EXPECTED. Installing everything; build a new image with prepare-image.sh."
    exit
fi
mv "$PREPARED/work" "$WORK"
echo "Using the prepared environment $FOUND from commit $(cat "$PREPARED/COMMIT")"
echo "found=true" >> "$GITHUB_OUTPUT"
