---
phase: 02-nethunter-core
plan: 04
status: complete
completed: 2026-12-01
requirements: [WIFI-01, WIFI-02, HID-01, BT-01, BT-02]
key_files:
  created:
    - scripts/verify_wifi_bt.sh
    - docs/RUNBOOK-WIFI.md
    - docs/RUNBOOK-BT-HID.md
---

# Plan 02-04 Summary: verify WiFi, HID and Bluetooth

## Results on device (crDroid 14 + kernel 4.19.325)

| Vector | Result |
|---|---|
| WiFi USB (TL-WN722N v1) | `wlan2` via ath9k_htc, monitor mode + commands verified by the user |
| HID | USB Arsenal `adb,hid` → `/dev/hidg0` + `/dev/hidg1`; text typed correctly on a Mac over the same cable as ADB |
| Bluetooth | internal WCN3990 BT is **not** exposed as HCI to Linux; USB dongle Conwise CW6622 (`0e5e:6622`) via OTG → `hci0` UP, `hcitool dev`/`scan` OK. Dongle is BT 2.x: no BLE (`lescan` I/O error) |
| `scripts/verify_wifi_bt.sh` | 26 PASS, 0 FAIL, 1 WARN, 3 SKIP (hardware not plugged) |

## Problems found and fixed

| Problem | Cause | Fix |
|---|---|---|
| USB Arsenal "No /dev/hidg0 or /dev/hidg1 is up" | crDroid's configfs `hid.usb0` holds hidg minor 0 | module `service.sh` removes it at boot |
| ADB lost on USB function change | usbarsenal restarts adbd | `persist.adb.tcp.port=5555`, ADB over WiFi (still set on device) |
| `hid-keyboard` typed garbage | one input line = one chord | one key per line |
| OTG device not detected after HID tests | port stuck in peripheral role | reboot with the device plugged |
| No USB BT driver | `CONFIG_BT_HCIBTUSB` off | `=m` + BCM/RTL helpers, packaged in the Magisk module |

## Open

- **SELinux — decided 2026-12-01:** Permissive accepted (attack-focused device; the NetHunter app runs
  `setenforce 0` when it starts the chroot). D-11 superseded; `sepolicy.rule` stays a skeleton.
- ADB over WiFi (`persist.adb.tcp.port`) removed after the HID tests; re-enable with
  `adb shell su -c 'setprop persist.adb.tcp.port 5555'` when HID work needs it.
- **BT-03 on hold (2026-12-03):** BlueZ 5.88 + `btk_server.py` (bluetoothd `--noplugin=input`, class 0x000540) advertise
  `NH-Lab-Keyboard`; the Android target finds it and starts pairing, but with the BT 2.x CW6622 clone the
  target asks for a legacy PIN the "keyboard" cannot confirm, and the dongle's inquiry/paging from our side
  finds nothing (weak RX). Next try: BT 4.0+ dongle (Secure Simple Pairing, Just Works).
- HID-02 (DuckyScript from the app) not yet run as a full scenario.
- BLE needs a BT 4.0+ dongle (CSR8510 genuine or RTL8761B + firmware).
