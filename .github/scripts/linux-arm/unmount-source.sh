#!/bin/bash
set -euo pipefail

SOURCE="${1:?pass the mount point of the sources}"

for target in /tmp/idroid-work/root/work/workspace "$SOURCE"; do
    if mountpoint -q "$target"; then
        sudo umount "$target" || sudo umount --lazy "$target"
    fi
done
