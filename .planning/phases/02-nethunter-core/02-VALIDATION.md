---
phase: 2
slug: nethunter-core
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-04-19
---

# Phase 2 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | bash scripts + ADB shell commands (hardware integration tests — no unit test framework) |
| **Config file** | none |
| **Quick run command** | `adb shell su -c "uname -r"` |
| **Full suite command** | `./scripts/verify_attack_vectors.sh` |
| **Estimated runtime** | ~120 seconds (requires physical device + USB adapter attached) |

---

## Sampling Rate

- **After every task commit:** Run `adb shell su -c "uname -r"` — verify kernel version after flash
- **After every plan wave:** Run `./scripts/verify_attack_vectors.sh` for vectors completed in that wave
- **Before `/gsd-verify-work`:** Full suite must be green + HID-02 and BT-03 manually confirmed
- **Max feedback latency:** ~120 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| Build fix | 01 | 1 | WIFI-01 | — | N/A | smoke | `docker run ... make -j$(nproc) Image.gz-dtb 2>&1 | tail -5` | ❌ W0 | ⬜ pending |
| Kernel flash | 02 | 2 | KERN | — | Boot intact | smoke | `adb shell su -c "uname -r"` | ❌ W0 | ⬜ pending |
| Magisk module | 03 | 2 | WIFI-01, BT-01 | — | Modules load at boot | smoke | `adb shell su -c "lsmod | grep ath9k_htc"` | ❌ W0 | ⬜ pending |
| WiFi monitor | 03 | 3 | WIFI-01, WIFI-02 | — | Monitor mode enabled | integration | `adb shell su -c "airmon-ng start wlan1 && iwconfig wlan1mon"` | ❌ W0 | ⬜ pending |
| HID gadget | 04 | 3 | HID-01 | — | hidg0 device present | integration | `adb shell ls /dev/hidg0` (requires physical USB cable) | ❌ W0 | ⬜ pending |
| HID keyboard | 04 | 3 | HID-02 | — | Keystrokes delivered | manual | Physical test only | N/A | ⬜ pending |
| BT config | 03 | 3 | BT-01 | — | BT_BNEP/BT_HIDP=y | smoke | `adb shell su -c "zcat /proc/config.gz \| grep BT_BNEP"` | ❌ W0 | ⬜ pending |
| BT scan | 05 | 3 | BT-02 | — | hci0 visible, scan works | integration | `adb shell su -c "hcitool scan"` | ❌ W0 | ⬜ pending |
| BadBT | 05 | 3 | BT-03 | — | Keyboard emulation | manual | Physical test after BT-02 | N/A | ⬜ pending |
| SELinux | 03 | 3 | SYS-01 | T-SELinux | Enforcing, no AVC denials for NH ops | smoke | `adb shell getenforce && adb shell su -c "dmesg \| grep avc \| wc -l"` | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `scripts/verify_attack_vectors.sh` — covers WIFI-01, WIFI-02, BT-01, BT-02, SYS-01 automated checks
- [ ] Physical test procedure documented for HID-02 and BT-03 (in plan acceptance criteria)
- [ ] Boot backup verification step in `flash_nethunter.sh`

*Existing infrastructure: none — all verification scripts are new.*

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| DuckyScript keystrokes delivered to target host | HID-02 | Requires physical USB cable to a second computer; ADB is unavailable while in USB gadget mode | Connect lavender via USB to target PC, run `hid-keyboard /dev/hidg0 keyboard < payload.txt`, verify keystrokes appear on target |
| BadBT keyboard emulation | BT-03 | Requires second BT-capable device as target; cannot be scripted over ADB | From Kali chroot run `hcitool scan`, pair with target, run BadBT tool, verify keystrokes received on target device |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 120s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
