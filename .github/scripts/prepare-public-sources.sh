#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PATCHES="$ROOT/.github/patches"

TELEGRAM_IOS_URL="${TELEGRAM_IOS_URL:-https://github.com/TelegramMessenger/Telegram-iOS.git}"
TELEGRAM_IOS_COMMIT="${TELEGRAM_IOS_COMMIT:-4334a025cfdfcbf10ed5d98d5f07914797e7c19f}"
LOOM_URL="${LOOM_URL:-https://github.com/TelegramMessenger/Loom.git}"
LOOM_COMMIT="${LOOM_COMMIT:-2bd5d6bfd3d170f2041bcc1e3e046d9d4307e6ed}"
XCODE27_RUST_CHANNEL="${XCODE27_RUST_CHANNEL:-1.100.1}"
SOURCE_MIRRORS="${SOURCE_MIRRORS:-/opt/source-mirrors}"
UPDATE_SOURCE_MIRRORS="${UPDATE_SOURCE_MIRRORS:-no}"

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
    tools/agent-harness
)
NESTED_SUBMODULES=(
    "submodules/libtgvoip cmake"
    "third-party/widget-sandbox packages/ios/Sources/CQuickJS/quickjs"
    "tools/agent-harness third-party/agent-desktop"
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

GIT_OPTIONS=(-c "url.https://github.com/.insteadOf=git@github.com:")

git_public() {
    git "${GIT_OPTIONS[@]}" "$@"
}

use_mirror() {
    local url="$1" commit="$2" mirror
    mirror="$SOURCE_MIRRORS/$(basename "$url" .git).git"
    if [ "$UPDATE_SOURCE_MIRRORS" = yes ] && ! git -C "$mirror" cat-file -e "$commit^{commit}" 2>/dev/null; then
        git init --quiet --bare --initial-branch=main "$mirror"
        git_public -C "$mirror" fetch --quiet --depth 1 --no-tags "$url" "+$commit:refs/heads/main"
    fi
    if [ "$(git -C "$mirror" rev-parse --verify --quiet refs/heads/main 2>/dev/null)" = "$commit" ]; then
        GIT_OPTIONS+=(-c protocol.file.allow=always -c "url.file://$mirror.insteadOf=$url")
        echo "using the local copy of $(basename "$url" .git) at $commit"
    fi
}

use_submodule_mirrors() {
    local repository="$ROOT/$1" path key url
    shift
    for path in "$@"; do
        key="$(git config -f "$repository/.gitmodules" --get-regexp '^submodule\..*\.path$' | awk -v path="$path" '$2 == path { print $1 }')"
        url="$(git config -f "$repository/.gitmodules" "${key%.path}.url")"
        use_mirror "$url" "$(git -C "$repository" rev-parse "HEAD:$path")"
    done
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

unapply_patch() {
    local repository="$ROOT/$1" patch="$2"
    if git -C "$repository" apply --reverse --check "$patch" 2>/dev/null; then
        git -C "$repository" apply --reverse "$patch"
        echo "reverted: $(basename "$patch")"
    fi
}

use_submodule_mirrors . "${SUBMODULES[@]}"
git_public -C "$ROOT" submodule update --init --depth 1 --jobs 8 -- "${SUBMODULES[@]}"
for entry in "${NESTED_SUBMODULES[@]}"; do
    read -r parent child <<< "$entry"
    use_submodule_mirrors "$parent" "$child"
    git_public -C "$ROOT/$parent" submodule update --init --depth 1 -- "$child"
done

use_mirror "$LOOM_URL" "$LOOM_COMMIT"
use_mirror "$TELEGRAM_IOS_URL" "$TELEGRAM_IOS_COMMIT"
checkout_commit packages/Loom "$LOOM_URL" "$LOOM_COMMIT"
checkout_commit submodules/telegram-ios "$TELEGRAM_IOS_URL" "$TELEGRAM_IOS_COMMIT"

if [ -e "$ROOT/submodules/telegram-ios/.git" ]; then
    unapply_patch submodules/telegram-ios "$PATCHES/telegram-ios-xcode27-telegram-core.patch"
fi
for engine in "${XCODE27_RUST_ENGINES[@]}"; do
    engine_path="$ROOT/submodules/telegram-ios/$engine"
    if [ -e "$engine_path/.git" ]; then
        git -C "$engine_path" checkout -- rust-toolchain.toml
    fi
done

use_submodule_mirrors submodules/telegram-ios "${TELEGRAM_IOS_SUBMODULES[@]}"
git_public -C "$ROOT/submodules/telegram-ios" submodule update --init --depth 1 --jobs 8 -- "${TELEGRAM_IOS_SUBMODULES[@]}"
sh "$ROOT/scripts/prepare-telegram-ios.sh"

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
