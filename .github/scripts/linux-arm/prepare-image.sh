#!/bin/bash
set -euo pipefail

ROOT=/opt/image-checkout
SCRIPTS="$ROOT/.github/scripts/linux-arm"
export RUNNER_TEMP=/opt/image-temp
export IDROID_RUNNER=/opt/idroid/action/scripts/run-xcodebuild-linux.sh
export IDROID_ROOT=/tmp/idroid-work/root
export IDROID_KERNEL=/tmp/idroid-work/build-ikernel/ikernel

if [ "$(uname -s) $(uname -m) $(id -un)" != "Linux aarch64 runner" ] || [ "$(cd "$(dirname "$0")" && pwd)" != "$SCRIPTS" ]; then
    echo "error: run this as the user runner on a new ARM machine, from a checkout in $ROOT" >&2
    exit 2
fi
if [ -n "$(git -C "$ROOT" status --porcelain --ignore-submodules)" ]; then
    echo "error: commit the changes in $ROOT first" >&2
    exit 1
fi

sudo systemctl mask --quiet tmp.mount systemd-tmpfiles-clean.timer
if mountpoint -q /tmp; then
    sudo umount --lazy /tmp
fi
sudo chmod 1777 /tmp
if [ "$(stat -c %d /tmp)" != "$(stat -c %d /opt)" ]; then
    echo "error: /tmp and /opt must be on the same disk" >&2
    exit 1
fi
sudo install -d -o runner -g runner /opt/idroid /opt/source-mirrors /opt/image-temp /opt/image-source
python3 - "$ROOT/.gitea/workflows/xcodebuild-linux-arm.yml" > /opt/image-temp/install-host-tools.sh <<'PY'
import sys
import yaml

steps = yaml.safe_load(open(sys.argv[1]))["jobs"]["app"]["steps"]
print(next(step["run"] for step in steps if step["name"] == "Install host tools"))
PY
bash -euo pipefail /opt/image-temp/install-host-tools.sh

"$SCRIPTS/prepare-host.sh"
"$SCRIPTS/mount-source.sh" /opt/image-source
git clone --quiet "file://$ROOT" /opt/image-source
UPDATE_SOURCE_MIRRORS=yes "$SCRIPTS/background.sh" start prepare-sources /opt/image-source/.github/scripts/linux-arm/prepare-sources.sh
"$SCRIPTS/install-idroid.sh" /tmp/idroid-work /opt/idroid/action
"$SCRIPTS/background.sh" wait prepare-sources
mkdir -p "$IDROID_ROOT/work/workspace"
sudo mount --bind /opt/image-source "$IDROID_ROOT/work/workspace"
"$SCRIPTS/guest.sh" guest-install-tools.sh

while pids="$(pgrep -f "^$IDROID_KERNEL ")"; do
    sudo kill -9 $pids || true
    sleep 1
done
"$SCRIPTS/unmount-source.sh" /opt/image-source
rm -rf /tmp/idroid-work/root/work/run.log /tmp/idroid-work/root/work/run.rc /tmp/idroid-work/root/work/run.sh /tmp/idroid-work/root/work/logs
"$SCRIPTS/setup-fingerprint.sh" > /opt/idroid/FINGERPRINT
git -C "$ROOT" rev-parse HEAD > /opt/idroid/COMMIT
mv /tmp/idroid-work /opt/idroid/work

sudo swapoff /mnt/idroid-swap
sudo rm -f /mnt/idroid-swap /mnt/source.img /tmp/ikernel-launchd.log
cd /
sudo rm -rf /tmp/xcode-toolchain /opt/image-temp /opt/image-source /opt/image-checkout
sudo rm -rf /home/runner/go /home/runner/.cache
sudo rm -f /home/runner/.ssh/authorized_keys /root/.ssh/authorized_keys /home/runner/.bash_history /root/.bash_history
sudo cloud-init clean --logs --machine-id
sudo journalctl --quiet --rotate --vacuum-time=1s
sudo fstrim /
sync
echo "Ready with setup $(cat /opt/idroid/FINGERPRINT)"
