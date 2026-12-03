#!/system/bin/sh
# Late-start: load ath9k_htc and its deps (D-05, D-07).
# cfg80211/mac80211 are built into the kernel (=y), so only the ath chain is insmod'ed.
# Firmware is overlaid by Magisk (system/etc/firmware + system/vendor/firmware), served by
# ueventd's firmware fallback (CONFIG_FW_LOADER_USER_HELPER_FALLBACK=y) when the adapter is plugged in.
MODDIR=${0%/*}
LOG=/data/local/tmp/nethunter-kernel-modules.log

{
  echo "== $(date) kernel $(uname -r)"

  # crDroid's init creates an unused configfs function hid.usb0 that takes minor 0,
  # so NetHunter's usbarsenal gets /dev/hidg1+hidg2 instead of hidg0+hidg1 and fails.
  # Remove it while it is not linked into the active config.
  HIDF=/config/usb_gadget/g1/functions/hid.usb0
  if [ -d "$HIDF" ] && ! ls -l /config/usb_gadget/g1/configs/b.1/ 2>/dev/null | grep -q 'hid.usb0'; then
    rmdir "$HIDF" && echo "hid.usb0 removed (frees /dev/hidg0 for USB Arsenal)"
  fi

  if [ "$(uname -r)" != "$(cat "$MODDIR/kernel.release")" ]; then
    echo "kernel mismatch: module built for $(cat "$MODDIR/kernel.release") — not loading"
    exit 0
  fi
  load_chain() {   # load modules in order, stop the chain at the first failure
    for m in "$@"; do
      [ -f "$MODDIR/modules/$m.ko" ] || { echo "$m: not packaged, skip"; continue; }
      if grep -q "^$m " /proc/modules; then
        echo "$m: already loaded"
      elif insmod "$MODDIR/modules/$m.ko"; then
        echo "$m: insmod OK"
      else
        echo "$m: insmod FAILED"
        return 1
      fi
    done
  }
  # WiFi: TP-Link TL-WN722N v1 (AR9271)
  load_chain ath ath9k_hw ath9k_common ath9k_htc
  # Bluetooth: USB dongles (generic HCI; Broadcom/Realtek helpers)
  load_chain btintel btbcm btrtl btusb
} >>"$LOG" 2>&1
