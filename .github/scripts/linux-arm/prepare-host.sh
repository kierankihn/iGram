#!/bin/bash
set -euo pipefail

sysctl vm.max_map_count vm.overcommit_memory
sudo sysctl -w vm.max_map_count=4194304
sudo fallocate -l 16G /mnt/idroid-swap
sudo chmod 600 /mnt/idroid-swap
sudo mkswap --quiet /mnt/idroid-swap
sudo swapon /mnt/idroid-swap
free -g
