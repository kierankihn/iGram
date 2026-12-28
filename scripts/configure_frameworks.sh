#!/bin/bash
set -euo pipefail


declare -a libs=("OpenH264" "OpenSSL" "libopus" "libvpx" "mozjpeg" "libwebp" "dav1d" "ffmpeg" "webrtc" "tde2e" "wallet-engine" "mtproto-engine" "nova-engine")
declare -a libname=("OpenH264" "OpenSSLEncryption" "libopus" "libvpx" "Mozjpeg" "libwebp" "dav1d" "ffmpeg" "webrtc" "tde2e" "WalletEngine" "MTProtoEngine" "NovaEngine")

arraylength=${#libs[@]}
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null && pwd )"
ROOT_DIR="$( cd "$SCRIPT_DIR/.." >/dev/null && pwd )"

. "$ROOT_DIR/buildbox/cache-paths.sh"
telegram_configure_caches "$ROOT_DIR"

sh "$ROOT_DIR/scripts/time-step.sh" telegram-ios sh "$SCRIPT_DIR/prepare-telegram-ios.sh"

. "$SCRIPT_DIR/framework-inputs.sh"


RebuildFile="${SCRIPT_DIR}/rebuild"

FORCE_REBUILD="no"
if grep -q yes "$RebuildFile"; then
    FORCE_REBUILD="yes"
fi

STAMP_CACHE="$( mktemp -d )"
trap 'rm -rf "$STAMP_CACHE"' EXIT
FRAMEWORK_XCODE_VERSION="$(xcodebuild -version | tr '\n' ' ')"

framework_timing() {
    FRAMEWORK_TIMING_ELAPSED=$(($(date +%s) - $2))
    echo "build-timing: $1 ${FRAMEWORK_TIMING_ELAPSED}s (exit 0)"
    if [ -n "${BUILD_TIMING_LOG:-}" ]; then
        printf '%s\t%s\t%s\n' "$1" "$FRAMEWORK_TIMING_ELAPSED" 0 >> "$BUILD_TIMING_LOG"
    fi
}

framework_name() {
    local i
    for (( i=0; i<${arraylength}; i++ )); do
        if [ "${libs[$i]}" = "$1" ]; then
            echo "${libname[$i]}"
        fi
    done
}

build_framework() {
    local LIB="$1"
    local FWNAME="$(framework_name "$LIB")"
    local BUILD_DIR STAMP_FILE PROJECT_DIR
    BUILD_DIR="$(framework_build_dir "$ROOT_DIR" "$LIB")"
    STAMP_FILE="$BUILD_DIR/.framework-stamp"
    framework_stamp "$ROOT_DIR" "$LIB" "$STAMP_CACHE" > "$STAMP_CACHE/$LIB"

    if [ "$FORCE_REBUILD" != "yes" ] && cmp -s "$STAMP_CACHE/$LIB" "$STAMP_FILE" && \
        framework_outputs_present "$ROOT_DIR" "$LIB" && framework_outputs_consistent "$ROOT_DIR" "$LIB"; then
        echo "framework-stamp: $LIB is up to date, skipping xcodebuild"
        return 0
    fi

    if [ "$FORCE_REBUILD" = "yes" ] || ! cmp -s "$STAMP_CACHE/$LIB" "$STAMP_FILE"; then
        echo "framework-stamp: $LIB requires a rebuild"
        if [ -f "$STAMP_FILE" ]; then
            diff "$STAMP_FILE" "$STAMP_CACHE/$LIB" | sed 's/^/framework-stamp:   /' || true
        fi
        rm -rf "$BUILD_DIR"
        framework_reset_outputs "$ROOT_DIR" "$LIB"
    else
        echo "framework-stamp: $LIB outputs are missing or inconsistent, repairing"
        case "$LIB" in
            wallet-engine|mtproto-engine|nova-engine) framework_reset_outputs "$ROOT_DIR" "$LIB" ;;
            *) rm -rf "$BUILD_DIR" ;;
        esac
    fi
    rm -f "$STAMP_FILE"

    PROJECT_DIR="$(framework_project_dir "$ROOT_DIR" "$LIB")"
    sh "$ROOT_DIR/scripts/time-step.sh" "framework-$LIB" \
        xcrun xcodebuild build \
        -project "$PROJECT_DIR/$FWNAME.xcodeproj" \
        -configuration Release BUILD_LIBRARY_FOR_DISTRIBUTION=YES \
        ${TELEGRAM_FRAMEWORK_ARCHS:+"ARCHS=$TELEGRAM_FRAMEWORK_ARCHS"} \
        -scheme "$FWNAME" \
        -derivedDataPath "$TELEGRAM_FRAMEWORK_DERIVED_DATA_PATH/$LIB" \
        -destination 'generic/platform=macOS'

    if ! framework_outputs_present "$ROOT_DIR" "$LIB" || ! framework_outputs_consistent "$ROOT_DIR" "$LIB"; then
        echo "error: $LIB did not produce complete, consistent outputs" >&2
        exit 1
    fi
    cp "$STAMP_CACHE/$LIB" "$STAMP_FILE"
}

DIRECTORY_PAIRS=(
    "${SCRIPT_DIR}/../core-xprojects/libopus/build/libopus/include,${SCRIPT_DIR}/../submodules/telegram-ios/submodules/OpusBinding/SharedHeaders/libopus/include"
    "${SCRIPT_DIR}/../core-xprojects/ffmpeg/build/ffmpeg/include,${SCRIPT_DIR}/../submodules/telegram-ios/submodules/FFMpegBinding/SharedHeaders/ffmpeg/include"
    "${SCRIPT_DIR}/../core-xprojects/webrtc/build/src,${SCRIPT_DIR}/../submodules/tgcalls/SharedHeaders/webrtc"
    "${SCRIPT_DIR}/../core-xprojects/openssl/build/openssl/include,${SCRIPT_DIR}/../submodules/tgcalls/SharedHeaders/openssl/include"
    "${SCRIPT_DIR}/../core-xprojects/libopus/build/libopus/include,${SCRIPT_DIR}/../submodules/tgcalls/SharedHeaders/libopus/include"
    "${SCRIPT_DIR}/../core-xprojects/libopus/build/libopus/webrtc,${SCRIPT_DIR}/../submodules/tgcalls/SharedHeaders/libopus/webrtc"
    "${SCRIPT_DIR}/../core-xprojects/ffmpeg/build/ffmpeg/include,${SCRIPT_DIR}/../submodules/tgcalls/SharedHeaders/ffmpeg/include"
    "${SCRIPT_DIR}/../submodules/telegram-ios/third-party/rnnoise/PublicHeaders,${SCRIPT_DIR}/../submodules/tgcalls/SharedHeaders/rnoise"
    "${SCRIPT_DIR}/../core-xprojects/libwebp/build/libwebp/include,${SCRIPT_DIR}/../submodules/libwebp/SharedHeaders/libwebp/include"
    "${SCRIPT_DIR}/../core-xprojects/openssl/build/openssl/include,${SCRIPT_DIR}/../submodules/telegram-ios/submodules/OpenSSLEncryptionProvider/SharedHeaders/openssl/include"
    "${SCRIPT_DIR}/../submodules/telegram-ios/submodules/EncryptionProvider/PublicHeaders,${SCRIPT_DIR}/../submodules/telegram-ios/submodules/OpenSSLEncryptionProvider/SharedHeaders/EncryptionProvider"
    "${SCRIPT_DIR}/../core-xprojects/Mozjpeg/build,${SCRIPT_DIR}/../submodules/Mozjpeg/SharedHeaders/libmozjpeg"
    "${SCRIPT_DIR}/../submodules/telegram-ios/third-party/mozjpeg/mozjpeg,${SCRIPT_DIR}/../submodules/Mozjpeg/SharedHeaders/ios-mozjpeg"
)


sync_framework_headers() {
    local HEADERS_STARTED pair SOURCE_DIR DEST_DIR
    HEADERS_STARTED=$(date +%s)
    for pair in "${DIRECTORY_PAIRS[@]}"; do
        IFS=',' read -r SOURCE_DIR DEST_DIR <<< "$pair"
        sh "$SCRIPT_DIR/sync-headers.sh" "$SOURCE_DIR" "$DEST_DIR"
    done

    sh "$SCRIPT_DIR/sync-headers.sh" \
        "$ROOT_DIR/submodules/telegram-ios/third-party/td/td" \
        "$ROOT_DIR/submodules/telegram-ios/third-party/td/TdBinding/SharedHeaders/td"
    framework_timing framework-headers "$HEADERS_STARTED"
}

install_rust_toolchains() {
    local CARGO_BIN="${CARGO:-}"
    local ENGINE
    if [ -z "$CARGO_BIN" ]; then
        CARGO_BIN="$(command -v cargo || echo "$HOME/.cargo/bin/cargo")"
    fi
    for ENGINE in mtproto-engine wallet-engine nova-engine; do
        (cd "$(framework_source_roots "$ROOT_DIR" "$ENGINE")" && "$CARGO_BIN" --version)
    done
}

run_task() {
    case "$1" in
        telegram-api) sh "$ROOT_DIR/scripts/time-step.sh" telegram-api python3 "$SCRIPT_DIR/prepare-telegram-api.py" ;;
        flat-serialization) sh "$ROOT_DIR/scripts/time-step.sh" flat-serialization python3 "$SCRIPT_DIR/prepare-flat-serialization.py" ;;
        lean-sync-core) sh "$ROOT_DIR/scripts/time-step.sh" lean-sync-core python3 "$SCRIPT_DIR/prepare-lean-sync-core.py" ;;
        rust-toolchains) install_rust_toolchains ;;
        framework-headers) sync_framework_headers ;;
        tlottie|tinyasr|litehtml-parser) sh "$ROOT_DIR/scripts/time-step.sh" "$1" sh "$ROOT_DIR/core-xprojects/$1/build.sh" ;;
        *) build_framework "$1" ;;
    esac
}

task_dependencies() {
    case "$1" in
        framework-headers) echo "${libs[*]}" ;;
        wallet-engine|mtproto-engine|nova-engine|tlottie|tinyasr|litehtml-parser) echo "rust-toolchains" ;;
        *) framework_dependencies "$1" ;;
    esac
}

task_is_ready() {
    local DEPENDENCY
    for DEPENDENCY in $(task_dependencies "$1"); do
        if [ "$(cat "$TASK_STATE/$DEPENDENCY.status" 2>/dev/null)" != 0 ]; then
            return 1
        fi
    done
}

start_task() {
    local TASK_NAME="$1"
    echo "framework-task: $TASK_NAME started"
    (
        trap 'echo "$?" > "$TASK_STATE/$TASK_NAME.result"; mv "$TASK_STATE/$TASK_NAME.result" "$TASK_STATE/$TASK_NAME.status"' EXIT
        run_task "$TASK_NAME"
    ) > "$TASK_STATE/$TASK_NAME.log" 2>&1 &
    echo "$!" > "$TASK_STATE/$TASK_NAME.pid"
}

run_tasks_in_parallel() {
    local PENDING="$*" RUNNING="" FAILED="" REMAINING TASK STATUS COUNT
    TASK_STATE="$STAMP_CACHE/tasks"
    mkdir -p "$TASK_STATE"
    while [ -n "$RUNNING" ] || { [ -n "$PENDING" ] && [ -z "$FAILED" ]; }; do
        REMAINING=""
        COUNT=0
        for TASK in $RUNNING; do
            if [ ! -f "$TASK_STATE/$TASK.status" ] && kill -0 "$(cat "$TASK_STATE/$TASK.pid")" 2>/dev/null; then
                REMAINING="$REMAINING $TASK"
                COUNT=$((COUNT + 1))
                continue
            fi
            STATUS="$(cat "$TASK_STATE/$TASK.status" 2>/dev/null || echo 1)"
            cat "$TASK_STATE/$TASK.log"
            if [ "$STATUS" != 0 ]; then
                echo "error: $TASK failed with exit status $STATUS" >&2
                FAILED="$FAILED $TASK"
            fi
        done
        RUNNING="$REMAINING"
        REMAINING=""
        for TASK in $PENDING; do
            if [ -z "$FAILED" ] && [ "$COUNT" -lt "$FRAMEWORK_JOBS" ] && task_is_ready "$TASK"; then
                start_task "$TASK"
                RUNNING="$RUNNING $TASK"
                COUNT=$((COUNT + 1))
            else
                REMAINING="$REMAINING $TASK"
            fi
        done
        PENDING="$REMAINING"
        if [ -n "$PENDING" ] && [ -z "$RUNNING" ] && [ -z "$FAILED" ]; then
            echo "error: nothing can start among:$PENDING" >&2
            return 1
        fi
        sleep 1
    done
    [ -z "$FAILED" ]
}

FRAMEWORK_JOBS="${TELEGRAM_FRAMEWORK_JOBS:-1}"
STAMPS_STARTED=$(date +%s)
if [ "$FRAMEWORK_JOBS" -gt 1 ]; then
    run_tasks_in_parallel libopus libvpx dav1d ffmpeg webrtc rust-toolchains lean-sync-core telegram-api \
        wallet-engine nova-engine OpenSSL tde2e OpenH264 mozjpeg libwebp mtproto-engine \
        flat-serialization framework-headers tlottie tinyasr litehtml-parser
else
    for TASK in telegram-api flat-serialization lean-sync-core "${libs[@]}" framework-headers tlottie tinyasr litehtml-parser; do
        run_task "$TASK"
    done
fi
framework_timing framework-stamps "$STAMPS_STARTED"
