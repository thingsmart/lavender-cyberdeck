# Kali NetHunter for Lavender (crDroid 14 / Android 14)

## What This Is

A complete Kali NetHunter port for the Xiaomi Redmi Note 7 (codename: lavender) running **crDroid 14 (Android 14, LineageOS 21 based, retrofit dynamic partitions)**. Custom-built 4.19 kernel (pix106 SouthWest 4.19.325 + NetHunter config + lavender boot fixes) with WiFi monitor mode and packet injection on external USB adapters, HID attacks (USB gadget), Bluetooth attacks via USB dongle, and a Magisk module for out-of-tree drivers and firmware. Installed with magiskboot (`flash_nethunter.sh`) + Magisk modules on a dedicated pentesting lab device.

*History: planned on LOS 20 (never existed for lavender) → LOS 17.1 (Android 10, 2026-04) → crDroid 14 (2026-12-01), because a 4.19 kernel cannot unlock LOS 17.1's `fileencryption=ice` data without risking it.*

## Core Value

Every NetHunter attack vector must work out of the box after flashing — WiFi monitor mode, HID attacks, Bluetooth attacks, and external USB adapter support. A broken attack tool is worse than no tool at all.

## Requirements

### Validated

<!-- Existing capabilities from current codebase (Android 10 build) -->

- ✓ Docker-based kernel build pipeline — existing (`build_kernel_phase4.sh`)
- ✓ macOS native kernel build pipeline — existing (`build_kernel_phase4_macos.sh`)
- ✓ AnyKernel3 flashable ZIP packaging — existing (`anykernel3-template/`)
- ✓ NetHunter kernel config management — existing (`lavender-nethunter_defconfig`)
- ✓ In-tree RTL8188EUS WiFi driver — existing (`drivers/aircrack/rtl8188eus/`)
- ✓ Build verification and logging — existing (build scripts)

### Active

<!-- New requirements for Android 13 / LOS 20 port -->

- [ ] Locate and validate kernel source compatible with LineageOS 20 (Android 13) on lavender
- [ ] Build custom kernel with full NetHunter patches for Android 13
- [ ] WiFi monitor mode and packet injection via external USB adapters
- [ ] HID attack support (USB gadget mode — DuckyHunter/BadUSB)
- [ ] Bluetooth attack support (BadBT, RFCOMM, BNEP, HIDP)
- [ ] External USB WiFi adapter drivers (ath9k_htc for TL-WN722N v1, RTL8188EUS for v2/v3, RTL8812AU for 5GHz)
- [ ] Full NetHunter app + kalifs chroot integration
- [ ] NetHunter installer package (one ZIP flash = everything)
- [ ] Internal WiFi functional after NetHunter kernel flash
- [ ] USB OTG functional for external adapters
- [ ] Magisk compatibility preserved after kernel flash

### Out of Scope

- Camera optimization — dedicated lab device, camera not needed
- VoLTE/carrier features — not a daily-driver phone
- Android 10 / LOS 17.1 support — abandoned 2026-12-01 (FBE ice incompatible with the 4.19 kernel)
- Custom ROM development — using the existing crDroid 14 build as base
- Kernel major version upgrade beyond 4.19 — SDM660 ROMs top out at 4.19 (no GKI)

## Context

**Previous attempts and failures:**
- OxygenOS adapted for lavender: BT attacks didn't work, WiFi monitor mode broken
- LineageOS 17.1 + NetHunter: HID attacks failed, external WiFi adapters not recognized
- Current LOS 20 + NetHunter (no custom kernel): unstable, most attack tools non-functional

**Existing codebase:**
- Complete Android 10 kernel build pipeline exists (Linux 4.4.234, Team-420 v3.5)
- Build scripts, AnyKernel3 template, defconfig management all proven for Android 10
- These build patterns and tooling can be adapted for the Android 13 kernel source
- Codebase map available at `.planning/codebase/`

**Device state:**
- Xiaomi Redmi Note 7 (lavender), Snapdragon 660 (SDM660), ARM64
- Currently running LineageOS 20 (Android 13)
- OrangeFox recovery installed
- Magisk rooted
- Dedicated lab/pentesting device — no daily-driver constraints

**WiFi adapter:**
- TP-Link TL-WN722N (v1 = Atheros AR9271 / ath9k_htc, v2/v3 = Realtek RTL8188EUS)
- Internal Qualcomm ATH10K has known remoteproc crash bug — external USB adapters are primary WiFi tools

**Key challenge:**
The existing kernel source (4.4.234) targets Android 10. Android 13 uses a newer kernel base. We need to find the kernel source used by LineageOS 20 for lavender, apply NetHunter patches to it, and build a new custom kernel from scratch.

## Constraints

- **Device**: Xiaomi Redmi Note 7 (lavender), SDM660, ARM64 — kernel must match this SoC exactly
- **Base ROM**: crDroid 14 v10.11 (Android 14) — kernel must boot its ramdisk (2SI) and retrofit super
- **Recovery**: OrangeFox R12.0 kernel_419 (reads Android 14 FBE; supports retrofit super)
- **Root**: Magisk — kernel flash must not break Magisk root
- **Build host**: macOS (primary) with Docker — build scripts must work on macOS
- **Partition**: boot partition at `/dev/block/bootdevice/by-name/boot`, non-A/B scheme

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Base ROM crDroid 14 (Android 14, 4.19) | LOS 20 never existed; LOS 17.1's FBE `ice` cannot be unlocked by 4.19 safely | ✓ Done 2026-12-01 |
| Kernel: pix106 SouthWest 4.19.325, GCC 11 in Docker, CC_WERROR off | maintained source with usable mac80211; GCC reproducible on macOS | ✓ Boots crDroid 14 |
| Flash with magiskboot (`flash_nethunter.sh`), not AnyKernel3 | SAR/legacy boot on LOS 17.1; script also handles kernel_dtb + cmdline | ✓ Used for every flash |
| SELinux Permissive accepted (supersedes D-11) | Attack-focused lab device; the NetHunter app sets permissive when it starts the chroot, as upstream NetHunter does | ✓ Decided 2026-12-01 |
| Out-of-tree drivers + firmware in a Magisk module | loaded per kernel release, no reflash for new modules | ✓ ath9k_htc, btusb |
| Dedicated lab device only | Simplifies build — no camera/VoLTE/daily-driver compromises needed | — Pending |
| Support ath9k_htc + RTL8188EUS for TL-WN722N | Covers both v1 and v2/v3 hardware revisions of user's adapter | ath9k_htc ✓ (v1 verified), RTL8188EUS pending (phase 3) |
| Full NetHunter (not Lite/Rootless) | User wants complete attack toolkit with kalifs chroot | ✓ NetHunter 2026.3 as Magisk module |
| Adapt existing build pipeline for new kernel | Proven Docker + macOS build scripts can be modified rather than rebuilt from scratch | — Pending |

---
*Last updated: 2026-12-01 after phase 2 (crDroid 14 base, all three vectors verified)*
