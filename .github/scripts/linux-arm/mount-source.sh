#!/bin/bash
set -euo pipefail

SOURCE="${1:?pass the mount point}"
IMAGE="${SOURCE_IMAGE:-/mnt/source.img}"
GUEST_VOLUME="${GUEST_VOLUME:-/tmp}"
LAST_GUEST_FILE_ID="$(stat -f -c %c "$GUEST_VOLUME")"
SOURCE_FILE_IDS=2000000

sudo truncate -s "${SOURCE_IMAGE_SIZE:-100G}" "$IMAGE"
sudo mkfs.ext4 -q -O casefold -E encoding=utf8 -N "$((LAST_GUEST_FILE_ID + SOURCE_FILE_IDS))" "$IMAGE"
mkdir -p "$SOURCE"
sudo mount -o loop,noatime,noinit_itable "$IMAGE" "$SOURCE"
DEVICE="$(findmnt -n -o SOURCE --mountpoint "$SOURCE")"
echo "$((LAST_GUEST_FILE_ID + 1))" | sudo tee "/sys/fs/ext4/$(basename "$DEVICE")/inode_goal" >/dev/null
sudo rmdir "$SOURCE/lost+found"
sudo chattr +F "$SOURCE"
sudo chown "$(id -u):$(id -g)" "$SOURCE"

PROBE="$(mktemp "$SOURCE/file-id.XXXXXX")"
PROBE_ID="$(stat -c %i "$PROBE")"
rm "$PROBE"
if [ "$PROBE_ID" -le "$LAST_GUEST_FILE_ID" ]; then
  echo "::error::$SOURCE hands out file id $PROBE_ID, which $GUEST_VOLUME can also use"
  exit 1
fi
