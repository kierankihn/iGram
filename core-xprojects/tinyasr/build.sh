#!/bin/sh

set -e
set -x

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
SOURCE_DIR="$ROOT_DIR/submodules/tinyasr"
ENGINE_TOOLCHAIN_FILE="$ROOT_DIR/submodules/telegram-ios/third-party/mtproto-engine/rust-toolchain.toml"
BUILD_DIR="$SCRIPT_DIR/build"
DEPLOYMENT_TARGET="10.13"

if [ ! -f "$SOURCE_DIR/Cargo.toml" ]; then
    echo "tinyasr sources are missing at $SOURCE_DIR"
    echo "Check out the submodule first:"
    echo "  git submodule update --init submodules/tinyasr"
    exit 1
fi

if [ ! -f "$ENGINE_TOOLCHAIN_FILE" ]; then
    echo "$ENGINE_TOOLCHAIN_FILE is missing."
    echo "tinyasr is built with the same Rust toolchain as mtproto-engine, wallet-engine and tlottie."
    exit 1
fi

TOOLCHAIN="$(sed -n 's/^channel *= *"\(.*\)"/\1/p' "$ENGINE_TOOLCHAIN_FILE")"

STAMP_FILE="$BUILD_DIR/stamp"
SOURCE_FINGERPRINT="$( (cd "$SOURCE_DIR" && find . -type f -not -path ./.git -not -path "./.git/*" -not -path "./target/*" -not -path "./web/*" -not -path "./models/*" -not -path ./Cargo.lock | LC_ALL=C sort | tr '\n' '\0' | xargs -0 shasum -a 256; shasum -a 256 < "$SCRIPT_DIR/build.sh"; echo "$TOOLCHAIN ${TELEGRAM_FRAMEWORK_ARCHS:-arm64 x86_64}") | shasum -a 256 | cut -d' ' -f1)"

library_digest() {
    shasum -a 256 < "$BUILD_DIR/libtinyasr.a" | cut -d' ' -f1
}

if [ -s "$BUILD_DIR/libtinyasr.a" ] && [ "$(cat "$STAMP_FILE" 2>/dev/null)" = "$SOURCE_FINGERPRINT $(library_digest)" ]; then
    echo "tinyasr is up to date"
    exit 0
fi
rm -f "$STAMP_FILE"

if [ -n "${CARGO:-}" ]; then
    CARGO_BIN="$CARGO"
elif command -v cargo >/dev/null 2>&1; then
    CARGO_BIN="$(command -v cargo)"
elif [ -x "$HOME/.cargo/bin/cargo" ]; then
    CARGO_BIN="$HOME/.cargo/bin/cargo"
else
    echo "cargo was not found. tinyasr is a Rust library; install the toolchain with:"
    echo "  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path --profile minimal"
    exit 1
fi

RUSTUP_BIN="$(dirname "$CARGO_BIN")/rustup"

if [ -x "$RUSTUP_BIN" ] && ! "$RUSTUP_BIN" run "$TOOLCHAIN" rustc --version >/dev/null 2>&1; then
    "$RUSTUP_BIN" toolchain install "$TOOLCHAIN" --profile minimal >/dev/null 2>&1
fi

mkdir -p "$BUILD_DIR/source"
rsync -a --delete --exclude target --exclude Cargo.lock --exclude .git --exclude web --exclude models "$SOURCE_DIR/" "$BUILD_DIR/source/"

INSTALLED_TARGETS=""
if [ -x "$RUSTUP_BIN" ]; then
    INSTALLED_TARGETS="$("$RUSTUP_BIN" target list --installed --toolchain "$TOOLCHAIN")"
fi

RUST_TARGETS=""
for ARCH in ${TELEGRAM_FRAMEWORK_ARCHS:-arm64 x86_64}; do
    case "$ARCH" in
        arm64) RUST_TARGETS="$RUST_TARGETS aarch64-apple-darwin" ;;
        *) RUST_TARGETS="$RUST_TARGETS $ARCH-apple-darwin" ;;
    esac
done

set --
for RUST_TARGET in $RUST_TARGETS; do
    if [ -x "$RUSTUP_BIN" ] && ! printf '%s\n' "$INSTALLED_TARGETS" | grep -qx "$RUST_TARGET"; then
        "$RUSTUP_BIN" target add --toolchain "$TOOLCHAIN" "$RUST_TARGET" >/dev/null 2>&1
    fi
    RUSTUP_TOOLCHAIN="$TOOLCHAIN" MACOSX_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET" CARGO_TARGET_DIR="$BUILD_DIR/lib" "$CARGO_BIN" rustc \
        --manifest-path "$BUILD_DIR/source/Cargo.toml" \
        --lib \
        --release \
        --offline \
        --features c-api \
        --crate-type staticlib \
        --target "$RUST_TARGET" \
        --config 'profile.release.lto=false'
    set -- "$@" "$BUILD_DIR/lib/$RUST_TARGET/release/libtinyasr.a"
done

MERGED_LIBRARY="$(mktemp "$BUILD_DIR/libtinyasr.XXXXXX")"
trap 'rm -f "$MERGED_LIBRARY"' EXIT
lipo -create "$@" \
    -output "$MERGED_LIBRARY"

if ! cmp -s "$MERGED_LIBRARY" "$BUILD_DIR/libtinyasr.a"; then
    mv "$MERGED_LIBRARY" "$BUILD_DIR/libtinyasr.a"
fi

echo "$SOURCE_FINGERPRINT $(library_digest)" > "$STAMP_FILE"
lipo -info "$BUILD_DIR/libtinyasr.a"
