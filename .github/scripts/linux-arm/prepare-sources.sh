#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SHIMS="$(mktemp -d)"
trap 'rm -rf "$SHIMS"' EXIT

cat > "$SHIMS/xcodebuild" <<'SHIM'
#!/bin/sh
if [ "$1" = -version ]; then
    printf 'Xcode 27.3\nBuild version 27C47\n'
fi
SHIM
chmod +x "$SHIMS/xcodebuild"

PATH="$SHIMS:$PATH" bash "$ROOT/.github/scripts/prepare-public-sources.sh"

TCP_CONNECTION="$ROOT/submodules/telegram-ios/submodules/MtProtoKit/Sources/MTTcpConnection.m"
sed -i 's#<CommonCrypto/CommonHMac.h>#<CommonCrypto/CommonHMAC.h>#' "$TCP_CONNECTION"
grep -qF '<CommonCrypto/CommonHMAC.h>' "$TCP_CONNECTION"

NOVA="$ROOT/submodules/nova/safe/embed"
LITEHTML="$ROOT/third-party/twidget/litehtml/html5"
sed -i -e '/^build x86_64-apple-darwin /d' \
    -e '/^ *"$BUILD_DIR\/libnova_embed_ffi-x86_64-apple-darwin.a" \\$/d' \
    -e 's/ x86_64-apple-darwin; do$/; do/' "$NOVA/build-xcframework.sh"
sed -i 's/ "x86_64 x86_64-apple-darwin 10.13"; do$/; do/' "$NOVA/check-personality.sh"
sed -i -e '/^build x86_64-apple-darwin /d' \
    -e 's# "$BUILD_DIR/liblh_html5-x86_64-apple-darwin.a"##' "$LITEHTML/build-xcframework.sh"
if grep -HnE '^[^#]*x86_64-apple-darwin' "$NOVA/build-xcframework.sh" "$NOVA/check-personality.sh" "$LITEHTML/build-xcframework.sh"; then
    echo "error: these scripts still build for x86_64" >&2
    exit 1
fi
