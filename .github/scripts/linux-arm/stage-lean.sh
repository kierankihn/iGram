#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
CACHE="${IDROID_ROOT:?}/private/var/root/Library/Caches/TelegramBuild/Lean"

read -r version platform checksum < <(python3 - "$ROOT/scripts/prepare-lean-sync-core.py" <<'PY'
import runpy
import sys

settings = runpy.run_path(sys.argv[1])
print(settings["VERSION"], *settings["RELEASES"]["arm64"])
PY
)
release="lean-$version-$platform"
mkdir -p "$CACHE"
work="$(mktemp -d "$CACHE/stage.XXXXXX")"
trap 'rm -rf "$work"' EXIT

curl -fsSL --retry 3 -o "$work/$release.tar.zst" \
    "https://github.com/leanprover/lean4/releases/download/v$version/$release.tar.zst"
printf '%s  %s\n' "$checksum" "$work/$release.tar.zst" | sha256sum --check -
zstd -dc "$work/$release.tar.zst" | tar -xf - -C "$work"
mv "$work/$release" "$CACHE/$release"
test -x "$CACHE/$release/bin/lean"
