#!/bin/bash
# flash_nethunter.sh — Flash the 4.19 NetHunter kernel to lavender via ADB + magiskboot.
#
# D-01: magiskboot kernel swap, NOT AnyKernel3 (SAR device, ramdisk_size=0)
# D-02: flashing only; build_nethunter_4.19.sh does the build
# D-04: magiskboot at /data/adb/magisk/magiskboot, boot at /dev/block/bootdevice/by-name/boot (no A/B)
#
# Usage:
#   ./flash_nethunter.sh                 # flash + reboot + verify
#   DRY_RUN=1 ./flash_nethunter.sh       # everything (backup, unpack, repack) except dd + reboot
#   ADB_SERIAL=192.168.1.50:5555 ./flash_nethunter.sh   # pick a device (default: the only one attached)
#
# Restore if it does not boot:
#   fastboot flash boot backups/boot_backup_<timestamp>.img
#   or in OrangeFox: Install → Image → /sdcard/boot_backup_<timestamp>.img → Boot
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
KERNEL_IMAGE="$PROJECT_DIR/out-los20/arch/arm64/boot/Image.gz-dtb"
KERNEL_RELEASE_FILE="$PROJECT_DIR/out-los20/include/config/kernel.release"
LOCAL_BACKUP_DIR="$PROJECT_DIR/backups"

BOOT_PARTITION="/dev/block/bootdevice/by-name/boot"
MAGISKBOOT="/data/adb/magisk/magiskboot"
WORK_DIR="/data/local/tmp/nhflash"
STAMP="$(date +%Y%m%d_%H%M%S)"
SDCARD_BACKUP="/sdcard/boot_backup_${STAMP}.img"
DRY_RUN="${DRY_RUN:-0}"
BOOT_TIMEOUT="${BOOT_TIMEOUT:-180}"

die() { echo "ERROR: $*" >&2; exit 1; }

# --- Device selection --------------------------------------------------------------
if [ -z "${ADB_SERIAL:-}" ]; then
    # (no mapfile: macOS ships bash 3.2)
    DEVS=$(adb devices | awk 'NR>1 && $2=="device" {print $1}')
    NDEV=$(printf '%s' "$DEVS" | grep -c . || true)
    [ "$NDEV" -eq 1 ] || {
        adb devices -l
        die "expected exactly 1 authorized device, found $NDEV (set ADB_SERIAL, or accept the USB debugging prompt)"
    }
    ADB_SERIAL="$DEVS"
fi
ADB=(adb -s "$ADB_SERIAL")
root() { "${ADB[@]}" shell "su -c '$1'" | tr -d '\r'; }

EXPECTED_RELEASE="$(cat "$KERNEL_RELEASE_FILE" 2>/dev/null || echo 4.19.)"

echo "================================================================"
echo "  NetHunter 4.19 kernel flash — lavender"
echo "  Device:   $ADB_SERIAL"
echo "  Image:    $KERNEL_IMAGE"
echo "  Expected: $EXPECTED_RELEASE"
[ "$DRY_RUN" = 1 ] && echo "  MODE:     DRY RUN (no write to boot, no reboot)"
echo "================================================================"

# 1. Image
[ -f "$KERNEL_IMAGE" ] || die "kernel image not found — run ./build_nethunter_4.19.sh first"
LOCAL_SHA=$(shasum -a 256 "$KERNEL_IMAGE" | cut -d' ' -f1)
echo "[1/8] Image: $(du -h "$KERNEL_IMAGE" | cut -f1), sha256 ${LOCAL_SHA:0:16}…"

# 2. Device identity
DEVICE=$("${ADB[@]}" shell getprop ro.product.device | tr -d '\r')
[ "$DEVICE" = lavender ] || die "device is '$DEVICE', not lavender"
CURRENT_KERNEL=$("${ADB[@]}" shell uname -r | tr -d '\r')
echo "[2/8] Device: $DEVICE, Android $("${ADB[@]}" shell getprop ro.build.version.release | tr -d '\r'), kernel $CURRENT_KERNEL"

# 3. Root + magiskboot
root id | grep -q 'uid=0' || die "no root (su -c id failed) — check Magisk / grant shell root"
root "test -x $MAGISKBOOT" || die "magiskboot not found at $MAGISKBOOT"
echo "[3/8] Root OK, magiskboot OK"

# 4. Backup: on the device (/sdcard, reachable from OrangeFox) AND on the Mac
echo "[4/8] Backing up boot partition..."
root "dd if=$BOOT_PARTITION of=$SDCARD_BACKUP bs=4096" >/dev/null 2>&1
mkdir -p "$LOCAL_BACKUP_DIR"
"${ADB[@]}" pull "$SDCARD_BACKUP" "$LOCAL_BACKUP_DIR/" >/dev/null
LOCAL_BACKUP="$LOCAL_BACKUP_DIR/$(basename "$SDCARD_BACKUP")"
BOOT_SIZE=$(stat -f%z "$LOCAL_BACKUP" 2>/dev/null || stat -c%s "$LOCAL_BACKUP")
[ "$BOOT_SIZE" -gt 1000000 ] || die "backup looks wrong ($BOOT_SIZE bytes)"
echo "  device: $SDCARD_BACKUP"
echo "  mac:    $LOCAL_BACKUP ($((BOOT_SIZE/1024/1024)) MB)"

# 5. Push image and check integrity
echo "[5/8] Pushing Image.gz-dtb..."
root "rm -rf $WORK_DIR && mkdir -p $WORK_DIR && chmod 777 $WORK_DIR"
"${ADB[@]}" push "$KERNEL_IMAGE" "$WORK_DIR/Image.gz-dtb" >/dev/null
REMOTE_SHA=$(root "sha256sum $WORK_DIR/Image.gz-dtb" | cut -d' ' -f1)
[ "$REMOTE_SHA" = "$LOCAL_SHA" ] || die "sha256 mismatch after push"
echo "  sha256 OK"

# 6. Unpack → swap kernel → repack (no write yet)
echo "[6/8] magiskboot unpack / swap / repack..."
root "cd $WORK_DIR && cp $SDCARD_BACKUP boot.img && $MAGISKBOOT unpack -h boot.img 2>&1" | sed 's/^/  | /'
# The stock LOS 17.1 cmdline carries swiotlb=1 (tuned for 4.4). On 4.19 it shrinks the DMA
# bounce buffer to nothing: IPA fails dma_map_single and panics at 0.35 s. Drop it.
root "cd $WORK_DIR && sed -i \"s/ swiotlb=1//\" header && grep -c swiotlb header || true" | grep -qx 0 \
    || die "could not remove swiotlb=1 from the boot cmdline"
echo "  cmdline: swiotlb=1 removed"
FILES=$(root "ls $WORK_DIR")
echo "  extracted: $(echo $FILES)"
echo "$FILES" | grep -qx kernel || die "magiskboot did not extract 'kernel'"
# magiskboot splits the stock appended-DTB kernel into 'kernel' + 'kernel_dtb' and re-appends
# kernel_dtb on repack. Image.gz-dtb already carries the 4.19 DTBs, so the stock (4.4) kernel_dtb
# must be removed, or the bootloader could pick the old device tree.
root "cd $WORK_DIR && cp Image.gz-dtb kernel && rm -f kernel_dtb && $MAGISKBOOT repack boot.img new-boot.img 2>&1" | sed 's/^/  | /'
# The kernel section of new-boot.img must be exactly our Image.gz-dtb.
root "mkdir -p $WORK_DIR/check && cd $WORK_DIR/check && $MAGISKBOOT unpack -n ../new-boot.img >/dev/null 2>&1; cat kernel kernel_dtb 2>/dev/null | sha256sum" \
    | cut -d' ' -f1 | grep -qx "$LOCAL_SHA" || die "kernel in new-boot.img differs from Image.gz-dtb"
echo "  kernel section == Image.gz-dtb (sha256 OK)"
NEW_SIZE=$(root "stat -c%s $WORK_DIR/new-boot.img")
[ "${NEW_SIZE:-0}" -gt 1000000 ] && [ "$NEW_SIZE" -le "$BOOT_SIZE" ] \
    || die "new-boot.img size $NEW_SIZE invalid (partition $BOOT_SIZE)"
echo "  new-boot.img: $((NEW_SIZE/1024/1024)) MB (partition $((BOOT_SIZE/1024/1024)) MB)"

if [ "$DRY_RUN" = 1 ]; then
    "${ADB[@]}" pull "$WORK_DIR/new-boot.img" "$LOCAL_BACKUP_DIR/new-boot_${STAMP}.img" >/dev/null
    echo ""
    echo "DRY RUN complete. Nothing written. new-boot.img saved to backups/ for inspection."
    echo "Test without flashing (needs unlocked bootloader): adb reboot bootloader && fastboot boot backups/new-boot_${STAMP}.img"
    exit 0
fi

# 7. Flash
echo "[7/8] Writing boot partition..."
root "dd if=$WORK_DIR/new-boot.img of=$BOOT_PARTITION bs=4096 && sync && echo FLASH_OK" | grep -q FLASH_OK \
    || die "dd failed — boot partition may be inconsistent: restore $LOCAL_BACKUP with fastboot NOW"
echo "  FLASH OK"

# 8. Reboot + verify
echo "[8/8] Rebooting, waiting up to ${BOOT_TIMEOUT}s..."
"${ADB[@]}" reboot
sleep 10
END=$(( $(date +%s) + BOOT_TIMEOUT ))
BOOTED=""
while [ "$(date +%s)" -lt "$END" ]; do
    BOOTED=$("${ADB[@]}" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)
    [ "$BOOTED" = 1 ] && break
    sleep 5
done

echo ""
echo "================================================================"
if [ "$BOOTED" != 1 ]; then
    echo "  STATUS: NOT BOOTED after ${BOOT_TIMEOUT}s"
    echo "  Restore:  adb reboot bootloader (or Power+VolDown) → fastboot flash boot $LOCAL_BACKUP"
    echo "  OrangeFox may also restore the stock boot automatically after a bootloop."
    echo "================================================================"
    exit 2
fi
NEW_KERNEL=$("${ADB[@]}" shell uname -r | tr -d '\r')
ROOT_AFTER=$(root id 2>/dev/null || echo "no root")
echo "  Kernel: $NEW_KERNEL"
echo "  Root:   $ROOT_AFTER"
echo "  Backup: $SDCARD_BACKUP / $LOCAL_BACKUP"
if [ "$NEW_KERNEL" = "$EXPECTED_RELEASE" ] && echo "$ROOT_AFTER" | grep -q 'uid=0'; then
    echo "  STATUS: SUCCESS"
    echo "================================================================"
else
    echo "  STATUS: UNEXPECTED (expected $EXPECTED_RELEASE with root)"
    echo "================================================================"
    exit 3
fi
