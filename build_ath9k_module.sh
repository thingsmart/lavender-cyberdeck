#!/bin/bash
# Package the nethunter-kernel-modules Magisk module for the kernel in out-los20/.
# Output: out-los20/nethunter-kernel-modules-<kernel.release>.zip
# Install: adb push <zip> /sdcard/Download/ && adb shell su -c magisk --install-module /sdcard/Download/<zip>
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC="$PROJECT_DIR/magisk-modules/nethunter-kernel-modules"
OUT="$PROJECT_DIR/out-los20"
FW_DIR="$OUT/.build/fw"
FW_URL="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/ath9k_htc"
KREL=$(cat "$OUT/include/config/kernel.release")
KO_DIR="$OUT/modules/lib/modules/$KREL/kernel/drivers/net/wireless/ath"
STAGE="$OUT/.build/magisk-module"
ZIP="$OUT/nethunter-kernel-modules-$KREL.zip"

for f in htc_9271-1.4.0.fw htc_7010-1.4.0.fw; do
    [ -s "$FW_DIR/$f" ] || { mkdir -p "$FW_DIR"; curl -sfL -o "$FW_DIR/$f" "$FW_URL/$f"; }
done

rm -rf "$STAGE" && mkdir -p "$STAGE/modules"
cp -R "$SRC/." "$STAGE/"
sed -i '' "s/^version=.*/version=$KREL/" "$STAGE/module.prop" 2>/dev/null || sed -i "s/^version=.*/version=$KREL/" "$STAGE/module.prop"
echo "$KREL" > "$STAGE/kernel.release"
for m in ath ath9k/ath9k_hw ath9k/ath9k_common ath9k/ath9k_htc; do
    cp "$KO_DIR/$m.ko" "$STAGE/modules/"
done
BT_DIR="$OUT/modules/lib/modules/$KREL/kernel/drivers/bluetooth"
for m in btintel btbcm btrtl btusb; do
    [ -f "$BT_DIR/$m.ko" ] && cp "$BT_DIR/$m.ko" "$STAGE/modules/"
done
# Firmware: new name (ath9k_htc/htc_9271-1.4.0.fw) and legacy fallback (htc_9271.fw),
# in both /system/etc/firmware and /vendor/firmware (both are ueventd firmware dirs).
for base in system/etc/firmware system/vendor/firmware; do
    mkdir -p "$STAGE/$base/ath9k_htc"
    cp "$FW_DIR/htc_9271-1.4.0.fw" "$FW_DIR/htc_7010-1.4.0.fw" "$STAGE/$base/ath9k_htc/"
    cp "$FW_DIR/htc_9271-1.4.0.fw" "$STAGE/$base/htc_9271.fw"
    cp "$FW_DIR/htc_7010-1.4.0.fw" "$STAGE/$base/htc_7010.fw"
done

rm -f "$ZIP"
(cd "$STAGE" && zip -qr -X "$ZIP" .)
echo "Module: $ZIP"
unzip -l "$ZIP" | tail -n +4 | awk '{print "  " $4}' | grep -v '^  $'
