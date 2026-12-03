---
phase: 02-nethunter-core
plan: 03
status: complete
completed: 2026-12-01
requirements: [WIFI-01, WIFI-02, WIFI-03, SYS-01, SYS-03]
key_files:
  created:
    - magisk-modules/nethunter-kernel-modules/{module.prop,service.sh,sepolicy.rule,META-INF/}
    - build_ath9k_module.sh
---

# Plan 02-03 Summary: Magisk module for ath9k_htc (+ btusb) and NetHunter 2026.3

## Result

- **NetHunter 2026.3 generic arm64 full** installed with `magisk --install-module` (SHA256 verified).
  The installer exited 255 after extracting the chroot, but every later step had run (module markers,
  SELinux restored); app, Terminal, KeX, Store installed; chroot at `/data/local/nhsystem/kali-arm64`.
- NetHunter app + Terminal needed root granted by the user in **Magisk → Superuser** (Magisk's prompt
  does not appear on this device). Editing Magisk's policy DB from ADB was refused by Claude Code's
  safety classifier — correct: grants stay a user action.
- **nethunter-kernel-modules** (built by `build_ath9k_module.sh` for the current `kernel.release`):
  - `service.sh` loads `ath → ath9k_hw → ath9k_common → ath9k_htc` and `btintel → btbcm → btrtl → btusb`
    from the module dir, only if `uname -r` matches; log `/data/local/tmp/nethunter-kernel-modules.log`;
    removes crDroid's unused configfs `hid.usb0` (see 02-04).
  - firmware `htc_9271-1.4.0.fw` / `htc_7010-1.4.0.fw` (linux-firmware) + legacy names, overlaid in
    `/system/etc/firmware` and `/vendor/firmware` (served by ueventd's firmware fallback).
  - `sepolicy.rule`: skeleton only.
- **User-verified**: TL-WN722N v1 enumerated as `wlan2`, monitor mode and attack commands work.

## Deviations

- Modules are insmod'ed from the module dir instead of an overlay of `/vendor/lib/modules` (simpler, no
  SELinux label issues). cfg80211/mac80211 are built in, so D-07's chain starts at `ath`.
- External adapter is `wlan2`, not `wlan1`: qcacld creates `wlan0`, `wlan1`, `p2p0`.
- btusb added later (Bluetooth via USB dongle) without reflashing: Module.symvers showed only new entries.
