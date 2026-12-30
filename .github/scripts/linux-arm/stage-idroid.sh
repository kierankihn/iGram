#!/bin/bash
set -euo pipefail

WORK="${1:?pass the iDroid work directory}"
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
COMMIT="${IDROID_COMMIT:-79ba48739d4cd0a5b33a269ef9be241efc5ccdf3}"
PROCESS_LIMIT="${IDROID_PROCESS_LIMIT:-1024}"

sudo mkdir -p "$WORK"
sudo chown "$(id -u):$(id -g)" "$WORK"
git -C "$WORK" init --quiet iDroid
git -C "$WORK/iDroid" fetch --quiet --depth 1 https://github.com/tiann/iDroid.git "$COMMIT"
git -C "$WORK/iDroid" checkout --quiet --detach FETCH_HEAD

sed -i "s/^inline constexpr int kMaxTasks = 512;/inline constexpr int kMaxTasks = $PROCESS_LIMIT;/" "$WORK/iDroid/kernel/ipc.h"
sed -i "s/^inline constexpr int kMaxProcs = 512;/inline constexpr int kMaxProcs = $PROCESS_LIMIT;/" "$WORK/iDroid/kernel/proc.h"
sed -i 's/hint == kHeapRangeLo ? &g_heap_cur : nullptr, 0, 0, 0);/hint == kHeapRangeLo ? \&g_heap_cur : nullptr, identity::mac() ? kNestingEnd : 0, identity::mac() ? g_guest_hi : 0, identity::mac() ? kNestingEnd : 0);/' "$WORK/iDroid/kernel/vm.cpp"
grep -H "g_heap_cur : nullptr, identity::mac() ? kNestingEnd" "$WORK/iDroid/kernel/vm.cpp"
grep -H "kMaxTasks = $PROCESS_LIMIT;" "$WORK/iDroid/kernel/ipc.h"
grep -H "kMaxProcs = $PROCESS_LIMIT;" "$WORK/iDroid/kernel/proc.h"
git -C "$WORK/iDroid" apply --verbose "$SCRIPTS/idroid-svc-signal.patch"
git -C "$WORK/iDroid" apply --verbose "$SCRIPTS/idroid-spawn-memory.patch"
git -C "$WORK/iDroid" apply --verbose "$SCRIPTS/idroid-mutex-slots.patch"

sysctl vm.max_map_count vm.overcommit_memory
sudo sysctl -w vm.max_map_count=4194304
sudo fallocate -l 16G /mnt/idroid-swap
sudo chmod 600 /mnt/idroid-swap
sudo mkswap --quiet /mnt/idroid-swap
sudo swapon /mnt/idroid-swap
free -g
