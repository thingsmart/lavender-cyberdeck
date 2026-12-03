# Phase 2: NetHunter Core - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-04-19
**Phase:** 02-nethunter-core
**Areas discussed:** Deployment method, Module loading strategy, ath9k_htc firmware, Phase scope

---

## Deployment Method

| Option | Description | Selected |
|--------|-------------|----------|
| Separate flash script | Keep build script clean; new flash_nethunter.sh for magiskboot | ✓ |
| Extend build script | Add --flash flag to existing build_nethunter_4.19.sh | |
| Manual ADB steps | Document commands, no new scripts | |

**User's choice:** Separate flash script

| Option | Description | Selected |
|--------|-------------|----------|
| Remove AnyKernel3 ZIP | Build script skips ZIP creation | ✓ |
| Keep but document | Keep ZIP with README note | |

**User's choice:** Remove AnyKernel3 ZIP output entirely

---

## Module Loading Strategy

| Option | Description | Selected |
|--------|-------------|----------|
| Magisk module | service.sh insmod at boot | ✓ |
| NetHunter nh_scripts | On-demand from NetHunter app | |
| Manual insmod | Push .ko + document commands | |

**User's choice:** Magisk module with service.sh

| Option | Description | Selected |
|--------|-------------|----------|
| /vendor/lib/modules/ via Magisk overlay | Standard Android location | ✓ |
| /data/local/nhsystem/modules/ | User-writable, easy ADB push | |

**User's choice:** /vendor/lib/modules/ via Magisk overlay

---

## ath9k_htc Firmware

| Option | Description | Selected |
|--------|-------------|----------|
| /vendor/firmware/ via Magisk | Same module handles .ko + firmware | ✓ |
| /etc/firmware/ symlink | Simple, ADB push | |
| Kali chroot /usr/lib/firmware/ | Won't work for kernel driver at boot | |

**User's choice:** /vendor/firmware/ via same Magisk module

| Option | Description | Selected |
|--------|-------------|----------|
| linux-firmware package from chroot | Already installed in Kali chroot | ✓ |
| Compile from source | open-ath9k-htc-firmware repo | |
| Download from kernel.org | Direct fetch from git.kernel.org | |

**User's choice:** Extract from existing Kali chroot installation

---

## Phase Scope

| Option | Description | Selected |
|--------|-------------|----------|
| Kernel + Magisk module verified | WiFi USB confirmed, HID+BT to Phase 3 | |
| All 3 attack vectors verified | WiFi USB + HID + BT hcitool scan | ✓ |
| Just kernel boots | Everything else to Phase 3 | |

**User's choice:** All 3 attack vectors verified in Phase 2

| Option | Description | Selected |
|--------|-------------|----------|
| Stay enforcing + Magisk policies | SELinux enforcing with targeted exceptions | ✓ |
| Kernel cmdline permissive | androidboot.selinux=permissive | |

**User's choice:** Stay SELinux enforcing, add Magisk sepolicy.rule exceptions

---

## Claude's Discretion

- Exact Magisk module file structure
- Whether ath9k dependencies ship as separate .ko files
- Specific SELinux domains to patch (determined from denial logs)
- Boot backup strategy in flash_nethunter.sh

## Deferred Ideas

- RTL8188EUS driver → Phase 3
- 5GHz adapter (RTL8812AU) → v2 backlog
- Full AnyKernel3 packaging → Phase 4
- ath9k regulatory domain override → Phase 3 if needed
