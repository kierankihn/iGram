#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PATCHES="$ROOT/.github/patches"

TELEGRAM_IOS_URL="${TELEGRAM_IOS_URL:-https://github.com/TelegramMessenger/Telegram-iOS.git}"
TELEGRAM_IOS_COMMIT="${TELEGRAM_IOS_COMMIT:-4334a025cfdfcbf10ed5d98d5f07914797e7c19f}"
LOOM_URL="${LOOM_URL:-https://github.com/TelegramMessenger/Loom.git}"
LOOM_COMMIT="${LOOM_COMMIT:-b4dfc82248e316d1c81fcc5b0c6c8c7fcde54471}"
XCODE27_RUST_CHANNEL="${XCODE27_RUST_CHANNEL:-1.100.1}"

SUBMODULES=(
    submodules/libtgvoip
    submodules/Sparkle
    submodules/tgcalls
    submodules/tg_owt
    submodules/libprisma
    submodules/regex
    submodules/tlottie
    submodules/nova
    submodules/tinyasr
    third-party/twidget
    third-party/widget-sandbox
)
NESTED_SUBMODULES=(
    "submodules/libtgvoip cmake"
    "third-party/widget-sandbox packages/ios/Sources/CQuickJS/quickjs"
)
TELEGRAM_IOS_SUBMODULES=(
    third-party/td/td
    third-party/mtproto-engine
    third-party/wallet-engine/wallet-engine
    third-party/dav1d/dav1d
    third-party/libvpx/libvpx
)
XCODE27_RUST_ENGINES=(
    third-party/wallet-engine/wallet-engine
    third-party/mtproto-engine
)

git_public() {
    git -c "url.https://github.com/.insteadOf=git@github.com:" "$@"
}

checkout_commit() {
    local path="$ROOT/$1" url="$2" commit="$3"
    if [ -e "$path/.git" ] && [ "$(git -C "$path" rev-parse HEAD 2>/dev/null)" = "$commit" ]; then
        echo "$1 is at $commit"
        return
    fi
    if [ ! -e "$path/.git" ]; then
        mkdir -p "$path"
        git -C "$path" init -q
    fi
    git_public -C "$path" fetch --depth 1 --no-tags "$url" "$commit"
    git -C "$path" checkout -q --detach FETCH_HEAD
    echo "$1 checked out at $commit"
}

apply_patch() {
    local repository="$ROOT/$1" patch="$2"
    if git -C "$repository" apply --reverse --check "$patch" 2>/dev/null; then
        echo "already applied: $(basename "$patch")"
    else
        git -C "$repository" apply "$patch"
        echo "applied: $(basename "$patch")"
    fi
}

git_public -C "$ROOT" submodule update --init --depth 1 --jobs 8 -- "${SUBMODULES[@]}"
for entry in "${NESTED_SUBMODULES[@]}"; do
    read -r parent child <<< "$entry"
    git_public -C "$ROOT/$parent" submodule update --init --depth 1 -- "$child"
done

checkout_commit packages/Loom "$LOOM_URL" "$LOOM_COMMIT"
checkout_commit submodules/telegram-ios "$TELEGRAM_IOS_URL" "$TELEGRAM_IOS_COMMIT"
git_public -C "$ROOT/submodules/telegram-ios" submodule update --init --depth 1 --jobs 8 -- "${TELEGRAM_IOS_SUBMODULES[@]}"

apply_patch submodules/telegram-ios "$PATCHES/telegram-ios-account-manager-shared-queue.patch"
for patch in "$PATCHES"/telegram-ios-ayu-*.patch; do
    if [ -f "$patch" ]; then
        apply_patch submodules/telegram-ios "$patch"
    fi
done

xcode_major="$(xcodebuild -version | awk 'NR == 1 { split($2, version, "."); print version[1] }')"
if [ "$xcode_major" -ge 27 ]; then
    apply_patch submodules/telegram-ios "$PATCHES/telegram-ios-xcode27-telegram-core.patch"
    for engine in "${XCODE27_RUST_ENGINES[@]}"; do
        toolchain="$ROOT/submodules/telegram-ios/$engine/rust-toolchain.toml"
        perl -pi -e "s/^channel = \"1\\.96\\.1\"\$/channel = \"$XCODE27_RUST_CHANNEL\"/" "$toolchain"
        grep -H '^channel' "$toolchain"
    done
    bash "$ROOT/scripts/xcode27.sh" apply
fi
