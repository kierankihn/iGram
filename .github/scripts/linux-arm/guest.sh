#!/bin/bash
set -euo pipefail

SCRIPT="${1:?pass a guest script from .github/scripts/linux-arm}"
shift

exec "${IDROID_RUNNER:?}" \
    --root "${IDROID_ROOT:?}" \
    --ikernel "${IDROID_KERNEL:?}" \
    --timeout "${GUEST_TIMEOUT:-1200}" \
    -- /bin/bash "/work/workspace/.github/scripts/linux-arm/$SCRIPT" "$@"
