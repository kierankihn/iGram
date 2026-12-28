#!/bin/sh

set -e

SOURCE_DIR="$1"
BUILD_DIR="$2"

if [ -z "$SOURCE_DIR" ] || [ -z "$BUILD_DIR" ]; then
    echo "Usage: $0 SOURCE_DIR BUILD_DIR"
    exit 1
fi

MESON_OPTIONS="--buildtype=release --default-library=static -Denable_tools=false -Denable_tests=false"

mkdir -p "$BUILD_DIR"

LIBRARIES=""

for ARCH in ${TELEGRAM_FRAMEWORK_ARCHS:-arm64 x86_64}; do
    mkdir -p "$BUILD_DIR/$ARCH"

    pushd "$BUILD_DIR/$ARCH"
    meson setup "$SOURCE_DIR" --cross-file="$PWD/../../dav1d-$ARCH.meson" $MESON_OPTIONS
    ninja
    popd

    LIBRARIES="$LIBRARIES $ARCH/src/libdav1d.a"
done

mkdir -p "$BUILD_DIR/dav1d/lib"

pushd "$BUILD_DIR"
lipo -create $LIBRARIES -output "$BUILD_DIR/dav1d/lib/libdav1d.a"
popd

mkdir -p "$BUILD_DIR/dav1d/include"
cp -R "$SOURCE_DIR/include/dav1d" "$BUILD_DIR/dav1d/include/"
if [ -f "$BUILD_DIR/arm64/include/dav1d/version.h" ]; then
    cp "$BUILD_DIR/arm64/include/dav1d/version.h" "$BUILD_DIR/dav1d/include/dav1d/version.h"
fi
