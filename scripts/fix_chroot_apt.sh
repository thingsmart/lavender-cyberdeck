#!/bin/bash
# Fix apt errors in NetHunter kali-arm64 chroot
# Run INSIDE chroot via: busybox_nh chroot /data/local/nhsystem/kali-arm64 /bin/bash /tmp/fix_chroot_apt.sh
# Prerequisite: busybox_nh mount -o remount,suid /data

export HOME=/root
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export DEBIAN_FRONTEND=noninteractive
export LANG=C.UTF-8

echo "=== Broken packages ==="
dpkg -l | grep -E '^[a-z][A-Z]' || echo "None"

echo "=== Purge cron-daemon-common (config-files state) ==="
dpkg --purge --force-all cron-daemon-common 2>&1 || true

echo "=== dpkg --configure -a ==="
dpkg --configure -a 2>&1

echo "=== apt-get --fix-broken install ==="
apt-get -y --fix-broken install 2>&1

echo "=== apt-get update ==="
apt-get update 2>&1 | grep -E 'Err|W:|E:' || echo "Update OK"

echo "=== apt-get upgrade (safe only) ==="
apt-get -y upgrade 2>&1 | tail -5

echo "=== Final check ==="
dpkg -l | grep -E '^[a-z][A-Z]' || echo "No broken packages — APT OK"
