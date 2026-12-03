#!/bin/bash
# verify_wifi_bt.sh — Verify the NetHunter attack vectors on the lavender via ADB.
#
# Default checks transmit nothing: kernel, root, SELinux, kernel configs, Magisk modules, firmware,
# chroot, internal WiFi, USB WiFi (monitor mode on/off with airmon-ng), USB HID gadget, Bluetooth hci0.
#
# Usage:
#   scripts/verify_wifi_bt.sh                    # passive checks
#   scripts/verify_wifi_bt.sh --inject           # + aireplay-ng -9 injection test (transmits: own lab only)
#   scripts/verify_wifi_bt.sh --bt-scan          # + hcitool scan (inquiry, 10 s)
#   ADB_SERIAL=192.168.1.50:5555 scripts/verify_wifi_bt.sh
#
# Exit code = number of FAILed checks. SKIP = hardware not plugged in (adapter, dongle) or option not set.
set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
EXPECTED_RELEASE="$(cat "$PROJECT_DIR/out-los20/include/config/kernel.release" 2>/dev/null || echo 4.19.)"
CHROOT=/data/local/nhsystem/kali-arm64
USB_IF="${USB_IF:-wlan2}"          # TL-WN722N v1 (wlan0/wlan1/p2p0 belong to the internal WCN3990)
DO_INJECT=0; DO_BTSCAN=0
for a in "$@"; do
    case "$a" in
        --inject) DO_INJECT=1 ;;
        --bt-scan) DO_BTSCAN=1 ;;
        -h|--help) sed -n 2,14p "$0"; exit 0 ;;
        *) echo "unknown option $a"; exit 2 ;;
    esac
done

if [ -z "${ADB_SERIAL:-}" ]; then
    ADB_SERIAL=$(adb devices | awk 'NR>1 && $2=="device" {print $1; exit}')
fi
[ -n "$ADB_SERIAL" ] || { echo "No authorized ADB device"; exit 2; }
ADB=(adb -s "$ADB_SERIAL")

PASS=0; FAIL=0; SKIP=0; WARN=0
ok()   { printf '  \033[32mPASS\033[0m  %s\n' "$*"; PASS=$((PASS+1)); }
ko()   { printf '  \033[31mFAIL\033[0m  %s\n' "$*"; FAIL=$((FAIL+1)); }
warn() { printf '  \033[35mWARN\033[0m  %s\n' "$*"; WARN=$((WARN+1)); }
skip() { printf '  \033[33mSKIP\033[0m  %s\n' "$*"; SKIP=$((SKIP+1)); }
root() { "${ADB[@]}" shell "su -c '$1'" 2>/dev/null | tr -d '\r'; }
kali() {  # run a command inside the Kali chroot (no single quotes in $1: it is wrapped in su -c '...')
    root "busybox_nh chroot $CHROOT /usr/bin/env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin HOME=/root TERM=dumb /bin/bash -c \"$1\""
}

echo "Device: $ADB_SERIAL   expected kernel: $EXPECTED_RELEASE"

echo "[system]"
KREL=$("${ADB[@]}" shell uname -r | tr -d '\r')
[ "$KREL" = "$EXPECTED_RELEASE" ] && ok "kernel $KREL" || ko "kernel is $KREL (expected $EXPECTED_RELEASE)"
root id | grep -q 'uid=0' && ok "root (Magisk)" || { ko "no root — grant Shell in Magisk → Superuser"; echo "Cannot continue without root."; exit "$FAIL"; }
SEL=$(root getenforce)
if [ "$SEL" = Enforcing ]; then ok "SELinux Enforcing"
else ok "SELinux $SEL (accepted: the NetHunter app sets it when the chroot starts — decision 2026-12-01)"; fi
CFG=$(root "zcat /proc/config.gz")
for c in MAC80211=y CFG80211_WEXT=y ATH9K_HTC=m BT_BNEP=y BT_HIDP=y BT_RFCOMM=y BT_HCIBTUSB=m USB_CONFIGFS_F_HID=y NFS_FS=y QCA_CLD_WLAN=y; do
    grep -qx "CONFIG_$c" <<<"$CFG" && ok "CONFIG_$c" || ko "CONFIG_$c missing"
done

echo "[magisk modules]"
MODS=$(root "ls /data/adb/modules")
for m in nethunter nethunter-kernel-modules; do
    grep -qx "$m" <<<"$MODS" && ok "module $m" || ko "module $m not installed"
done
LOADED=$(root "cat /proc/modules" | awk '{print $1}')
for m in ath9k_htc ath9k_common ath9k_hw ath btusb; do
    grep -qx "$m" <<<"$LOADED" && ok "loaded $m" || ko "$m not loaded (see /data/local/tmp/nethunter-kernel-modules.log)"
done
root "ls /vendor/firmware/ath9k_htc/htc_9271-1.4.0.fw /system/etc/firmware/htc_9271.fw" >/dev/null && \
    [ "$(root "ls /vendor/firmware/ath9k_htc/htc_9271-1.4.0.fw /system/etc/firmware/htc_9271.fw" | wc -l)" -eq 2 ] \
    && ok "ath9k_htc firmware overlaid" || ko "htc_9271 firmware missing"

echo "[chroot]"
if [ -n "$(root "ls $CHROOT/usr/bin/apt")" ]; then ok "Kali rootfs at $CHROOT"; else ko "Kali rootfs missing at $CHROOT"; fi
if [ "$(root "mount" | grep -c "$CHROOT")" -gt 0 ]; then
    ok "chroot mounted"
    CHROOT_UP=1
else
    skip "chroot not mounted — open NetHunter → Kali Chroot Manager → Start"
    CHROOT_UP=0
fi

echo "[wifi]"
INET=$(root "ip -br link" )
grep -q '^wlan0 ' <<<"$INET" && ok "internal WiFi wlan0 present" || ko "internal WiFi wlan0 missing (qcacld)"
if grep -q "^$USB_IF " <<<"$INET"; then
    root "ls -l /sys/class/net/$USB_IF/device/driver" | grep -q ath9k_htc \
        && ok "$USB_IF driven by ath9k_htc" || ko "$USB_IF is not ath9k_htc"
    if [ "$CHROOT_UP" = 1 ]; then
        kali "airmon-ng start $USB_IF >/dev/null 2>&1; true"
        MON=""
        for _ in 1 2 3 4 5; do   # the monitor vif appears asynchronously
            MON=$(kali "iw dev ${USB_IF}mon info 2>/dev/null | grep -o type.monitor")
            [ "$MON" = "type monitor" ] && break
            sleep 2
        done
        if [ "$MON" = "type monitor" ]; then
            ok "monitor mode (${USB_IF}mon via airmon-ng)"
            if [ "$DO_INJECT" = 1 ]; then
                INJ=$(kali "timeout 60 aireplay-ng -9 ${USB_IF}mon 2>&1")
                grep -q 'Injection is working' <<<"$INJ" \
                    && ok "packet injection (aireplay-ng -9)" || ko "injection test failed"
            else
                skip "injection test (use --inject, transmits)"
            fi
        else
            ko "airmon-ng start $USB_IF did not produce a monitor interface"
        fi
        kali "airmon-ng stop ${USB_IF}mon >/dev/null 2>&1; true"
    else
        skip "monitor mode test (chroot not mounted)"
    fi
else
    skip "$USB_IF not present — plug the TL-WN722N v1 via OTG"
fi

echo "[hid]"
if [ "$(root "ls -d /config/usb_gadget/g1/functions/hid.usb0" )" ]; then
    ko "hid.usb0 still present (USB Arsenal would get hidg1/hidg2) — check module service.sh"
else
    ok "hid.usb0 removed, /dev/hidg0 is free for USB Arsenal"
fi
if [ -n "$(root "ls /dev/hidg0")" ]; then
    ok "/dev/hidg0 active (USB Arsenal adb,hid)"
else
    skip "/dev/hidg0 not active — NetHunter → USB Arsenal → adb,hid (keep ADB on WiFi)"
fi

echo "[bluetooth]"
if [ -n "$(root "ls /sys/class/bluetooth/hci0")" ]; then
    BUS=$(root "cat /sys/class/bluetooth/hci0/device/../idVendor 2>/dev/null"):$(root "cat /sys/class/bluetooth/hci0/device/../idProduct 2>/dev/null")
    ok "hci0 present (USB $BUS)"
    if [ "$CHROOT_UP" = 1 ]; then
        kali "hciconfig hci0 up; hcitool dev" | grep -q hci0 && ok "hcitool dev sees hci0" || ko "hcitool dev does not list hci0"
        if [ "$DO_BTSCAN" = 1 ]; then
            N=$(kali "timeout 20 hcitool scan 2>&1 | tail -n +2 | grep -c :")
            ok "hcitool scan ran ($N device(s) found)"
        else
            skip "Bluetooth inquiry (use --bt-scan)"
        fi
    fi
else
    skip "no hci0 — plug a USB Bluetooth dongle (internal BT is not exposed as HCI); reboot if OTG is not detected"
fi

echo ""
echo "Result: $PASS PASS, $FAIL FAIL, $WARN WARN, $SKIP SKIP"
exit "$FAIL"
