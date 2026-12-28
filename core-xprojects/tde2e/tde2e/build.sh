#!/bin/sh

set -e
set -x

SOURCE_DIR="$1"
BUILD_DIR="$2"
OPENSSL_DIR="$3"

if [ -z "$SOURCE_DIR" ] || [ -z "$BUILD_DIR" ] || [ -z "$OPENSSL_DIR" ]; then
    echo "Usage: $0 SOURCE_DIR BUILD_DIR OPENSSL_DIR"
    echo "Example: $0 /path/to/td /path/to/build /path/to/openssl"
    exit 1
fi

openssl_crypto_library="${OPENSSL_DIR}/lib/libcrypto.a"
options=""
options="$options -DOPENSSL_FOUND=1"
#options="$options -DOPENSSL_CRYPTO_LIBRARY=${openssl_crypto_library}"
options="$options -DOPENSSL_INCLUDE_DIR=${OPENSSL_DIR}/include"
options="$options -DCMAKE_BUILD_TYPE=Release"

REPOSITORY_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
REPOSITORY_ROOT_PHYSICAL="$(cd "$REPOSITORY_ROOT" && pwd -P)"
PATH_PREFIX_MAP="-fmacro-prefix-map=$REPOSITORY_ROOT=telegrammacos -fmacro-prefix-map=$REPOSITORY_ROOT_PHYSICAL=telegrammacos -fmacro-prefix-map=$HOME=~"

# Step 1: Generate TDLib source files once
GEN_DIR="$BUILD_DIR/native-gen"
mkdir -p "$GEN_DIR"
pushd "$GEN_DIR"
cmake -DTD_GENERATE_SOURCE_FILES=ON "$SOURCE_DIR"
cmake --build . -- -j$(sysctl -n hw.ncpu)
popd

ARCHITECTURES="${TELEGRAM_FRAMEWORK_ARCHS:-arm64 x86_64}"
TDE2E_LIBRARIES=""
TDUTILS_LIBRARIES=""

for ARCH in $ARCHITECTURES; do
    echo "Building for $ARCH..."
    mkdir -p "$BUILD_DIR/$ARCH"
    pushd "$BUILD_DIR/$ARCH"

    cmake "$SOURCE_DIR" \
        -DCMAKE_OSX_ARCHITECTURES=$ARCH \
        -DCMAKE_C_FLAGS="$PATH_PREFIX_MAP" \
        -DCMAKE_CXX_FLAGS="$PATH_PREFIX_MAP" \
        $options

    cmake --build . --target tde2e -j$(sysctl -n hw.ncpu)
    popd

    TDE2E_LIBRARIES="$TDE2E_LIBRARIES $ARCH/tde2e/libtde2e.a"
    TDUTILS_LIBRARIES="$TDUTILS_LIBRARIES $ARCH/tdutils/libtdutils.a"
done

UNIVERSAL_DIR="$BUILD_DIR/tde2e"
mkdir -p "$UNIVERSAL_DIR/lib"

pushd "$BUILD_DIR"
lipo -create $TDE2E_LIBRARIES -output "$UNIVERSAL_DIR/lib/libtde2e.a"
lipo -create $TDUTILS_LIBRARIES -output "$UNIVERSAL_DIR/lib/libtdutils.a"
popd

echo "Libraries for $ARCHITECTURES created in $UNIVERSAL_DIR/lib"
