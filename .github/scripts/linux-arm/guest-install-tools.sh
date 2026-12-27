#!/bin/bash
set -euo pipefail

. "$(dirname "$0")/guest-environment.sh"
git config --global --add safe.directory '*'

build_from_source() {
    local name="$1" url="$2" checksum="$3" work
    work="$(mktemp -d)"
    curl -fsSL --retry 3 -o "$work/source.tar" "$url"
    printf '%s  %s\n' "$checksum" "$work/source.tar" | shasum -a 256 -c -
    mkdir "$work/source"
    tar -xf "$work/source.tar" -C "$work/source" --strip-components 1
    if ! (cd "$work/source" && ./configure --prefix="$BUILD_TOOLS" && make -j"$(sysctl -n hw.ncpu)" && make install) > "$work/build.log" 2>&1; then
        tail -60 "$work/build.log"
        return 1
    fi
    rm -rf "$work"
    "$BUILD_TOOLS/bin/$name" --version | head -1
}

python3 -m pip install --quiet --user cmake==3.31.6 ninja==1.11.1.4 meson==1.7.2 &
pip_job=$!
build_from_source nasm https://www.nasm.us/pub/nasm/releasebuilds/3.02/nasm-3.02.tar.xz \
    87336eba53b4acfe917424ab5d500d2b0054d9f5148d35c2273ccf2cfb712f0d &
nasm_job=$!
build_from_source yasm https://www.tortall.net/projects/yasm/releases/yasm-1.3.0.tar.gz \
    3dce6601b495f5b3d45b59f7d2492a340ee7e84b5beca17e48f862502bd5603f &
yasm_job=$!
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path --profile minimal --default-toolchain none

wait "$pip_job"
wait "$nasm_job"
wait "$yasm_job"
cmake --version | head -1
ninja --version
meson --version
rustup --version
