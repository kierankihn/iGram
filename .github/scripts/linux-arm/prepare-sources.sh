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

TDE2E_BUILD="$ROOT/core-xprojects/tde2e/tde2e/build.sh"
sed -i 's/-DCMAKE_OSX_ARCHITECTURES=x86_64/& -DCMAKE_SYSTEM_NAME=Darwin/' "$TDE2E_BUILD"
grep -q 'x86_64 -DCMAKE_SYSTEM_NAME=Darwin' "$TDE2E_BUILD"

TCP_CONNECTION="$ROOT/submodules/telegram-ios/submodules/MtProtoKit/Sources/MTTcpConnection.m"
sed -i 's#<CommonCrypto/CommonHMac.h>#<CommonCrypto/CommonHMAC.h>#' "$TCP_CONNECTION"
grep -qF '<CommonCrypto/CommonHMAC.h>' "$TCP_CONNECTION"

NOVA_CHECK="$ROOT/submodules/nova/safe/embed/check-personality.sh"
sed -i 's# || arch -x86_64 /usr/bin/true 2>/dev/null; then#; then#' "$NOVA_CHECK"
grep -qF 'if [ "$arch" = "$(uname -m)" ]; then' "$NOVA_CHECK"
