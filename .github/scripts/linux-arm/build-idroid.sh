#!/bin/bash
set -euo pipefail

WORK="${1:?pass the iDroid work directory}"

cmake -S "$WORK/iDroid" -B "$WORK/build-ikernel" -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build "$WORK/build-ikernel" -j"$(nproc)"
