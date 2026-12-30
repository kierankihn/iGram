#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
sha256sum build-idroid.sh download-toolchain.sh guest-environment.sh guest-install-tools.sh \
    idroid-*.patch install-idroid.sh stage-idroid.sh stage-lean.sh | sha256sum | cut -c1-20
