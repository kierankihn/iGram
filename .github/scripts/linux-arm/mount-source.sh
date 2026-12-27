#!/bin/bash
set -euo pipefail

SOURCE="${1:?pass the mount point}"
IMAGE="${SOURCE_IMAGE:-/mnt/source.img}"

sudo truncate -s "${SOURCE_IMAGE_SIZE:-100G}" "$IMAGE"
sudo mkfs.ext4 -q -O casefold -E encoding=utf8 "$IMAGE"
mkdir -p "$SOURCE"
sudo mount -o loop,noatime "$IMAGE" "$SOURCE"
sudo rmdir "$SOURCE/lost+found"
sudo chattr +F "$SOURCE"
sudo chown "$(id -u):$(id -g)" "$SOURCE"
