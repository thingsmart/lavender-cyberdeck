---
phase: 01-kernel-foundation
plan: 03
status: complete
completed: 2026-04-18
duration: 45 min
---

# Plan 01-03 Summary: Attack Vector Verification (Stock 4.4 Kernel)

## What Was Done

Performed comprehensive attack vector testing on the current device state:
- ROM: LineageOS 17.1 (Android 10)
- Kernel: 4.4.302-OrangeFox-lavender-LOS20+
- NetHunter: 2024.1 generic arm64
- Kali chroot: healthy, apt working

## Attack Vector Results

| Vector | Status | Notes |
|--------|--------|-------|
| WiFi monitor mode (internal ATH10K) | PARTIAL | Works via `iw`, NOT via airmon-ng |
| WiFi monitor mode (TL-WN722N USB) | BLOCKED | `CONFIG_MAC80211=NOT SET` |
| HID attacks | KERNEL CAPABLE | `CONFIG_USB_CONFIGFS_F_HID=y`, needs USB cable test |
| Bluetooth attacks | BLOCKED | `CONFIG_BT_BNEP=NOT SET`, `CONFIG_BT_HIDP=NOT SET` |
| Magisk root | WORKS | `su -c id` = root ✓ |
| Kali chroot | WORKS | apt, airmon-ng, aircrack-ng, bluez tools present |

## Key Findings

### Internal ATH10K — Monitor Mode Works via iw
- `iw phy phy0 info` shows `monitor` in Supported interface modes
- `iw dev wlan0 set type monitor` succeeds (no kernel crash, device recovered)
- `CONFIG_CFG80211_WEXT=NOT SET` → `airmon-ng` and `iwconfig` do not recognize the interface
- Practical use: `iw dev wlan0 set type monitor && ip link set wlan0 up` then use tools directly
- Risk: known ATH10K remoteproc crash bug under heavy packet injection load (requires reboot)

### External USB WiFi (TL-WN722N AR9271) — Blocked
- `CONFIG_MAC80211=NOT SET` — the mac80211 subsystem is absent from the 4.4 kernel
- `CONFIG_ATH9K_HTC=NOT SET` — ath9k_htc driver absent
- ath9k_htc requires mac80211 as a dependency → no path to external adapter without custom kernel
- Fix: 4.19 custom kernel with `CONFIG_MAC80211=y`, `CONFIG_ATH9K_HTC=y`, `CONFIG_CFG80211_WEXT=y`

### HID Attacks — Kernel Capable, Pending Physical Test
- `CONFIG_USB_CONFIGFS_F_HID=y` compiled into stock kernel
- configfs mounted at `/config`, gadget `g1` exists
- `hid.usb0` function created and configured with standard HID keyboard descriptor (8-byte report)
- Function linked to `configs/b.1/` — ready for enumeration
- `/dev/hidg0` does NOT appear without a USB host connected (normal — gadget enumerates on connect)
- `hid-keyboard` binary at `/system/xbin/hid-keyboard` is ready
- **Requires physical USB cable to target host to fully test — not testable via WiFi ADB**

### Bluetooth Attacks — Blocked at Kernel Level
- `CONFIG_BT_BNEP=NOT SET` — no Bluetooth NAP/PAN networking
- `CONFIG_BT_HIDP=NOT SET` — no Bluetooth HID profile (required for BadBT/keyboard injection)
- `hcitool dev` returns empty — no HCI devices exposed to Linux userspace
- Android BT stack uses Qualcomm BTFM/slim path (not accessible to bluez/hcitool)
- `bluez` and `kali-tools-bluetooth` packages ARE installed in the chroot (ready for when kernel supports it)
- Fix: custom kernel with `CONFIG_BT_BNEP=y`, `CONFIG_BT_HIDP=y`

## Stock Kernel Config Gaps (must be fixed in Phase 2)

| Config | Current | Required | Impact |
|--------|---------|----------|--------|
| `CONFIG_MAC80211` | NOT SET | `=y` | External USB WiFi (ath9k_htc, RTL) |
| `CONFIG_ATH9K_HTC` | NOT SET | `=y` | TL-WN722N v1 (AR9271) |
| `CONFIG_CFG80211_WEXT` | NOT SET | `=y` | airmon-ng, iwconfig compat |
| `CONFIG_BT_BNEP` | NOT SET | `=y` | Bluetooth NAP/PAN networking |
| `CONFIG_BT_HIDP` | NOT SET | `=y` | Bluetooth HID attacks (BadBT) |

## Decisions Made

- **Internal ATH10K monitor mode is usable as fallback** for WiFi scanning/capture on same-band targets, even without external adapter. Use `iw` not `airmon-ng`.
- **HID attacks are viable on stock kernel** — deferred to physical USB test, not a blocker for Phase 2.
- **Custom 4.19 kernel is required** to unblock WiFi USB attacks and Bluetooth attacks.
- **4.19 build target confirmed**: must enable mac80211, ath9k_htc, cfg80211_wext, bt_bnep, bt_hidp.

## Phase 1 Completion Status

Phase 01-kernel-foundation is functionally complete:
- ✅ LOS 17.1 installed and stable
- ✅ Magisk root working
- ✅ NetHunter 2024.1 installed
- ✅ Kali chroot healthy with attack tools present
- ✅ Attack vector baseline established (what works / what needs custom kernel)
- ⏳ HID attacks: kernel-capable, physical USB test pending (low priority — unblock WiFi/BT first)
- 🔴 WiFi USB monitor mode: requires Phase 2 custom kernel
- 🔴 Bluetooth attacks: requires Phase 2 custom kernel

## Next Phase

**Phase 2: Custom 4.19 kernel** — enable mac80211, ath9k_htc, cfg80211_wext, bt_bnep, bt_hidp.
The 4.19 kernel build scaffolding (`build_nethunter_4.19.sh`, `out-los20/`, `Kernel/kernel-lavender-4.19`) is already in the repo.
