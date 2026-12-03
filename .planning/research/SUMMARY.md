# Project Research Summary

**Project:** Kali NetHunter Android 13 Port for Redmi Note 7
**Domain:** Android kernel development / Security tooling
**Researched:** 2026-02-08
**Confidence:** MEDIUM (70%)

## Executive Summary

Porting Kali NetHunter from Android 10 (kernel 4.4.234) to Android 13 (LineageOS 20) on the Redmi Note 7 (lavender) is a kernel migration project, not a typical software port. The recommended approach is to find and use the LineageOS 20 kernel source for lavender (expected kernel 4.14 or 4.19 LTS), rebuild it with Clang 14+ toolchain, and carefully rebase NetHunter patches onto the newer kernel. This requires addressing significant API changes in the wireless subsystem (cfg80211/mac80211), USB gadget configfs structure, and Android 13's stricter SELinux policies.

The most critical finding is that the existing Android 10 defconfig has Bluetooth attack support disabled (`CONFIG_BT_BNEP` and `CONFIG_BT_HIDP` are missing), which explains prior Bluetooth attack failures. The Android 13 port must enable these from day one. WiFi attacks will rely on external USB adapters via OTG since the internal Qualcomm ATH10K has known stability issues in monitor mode. The toolchain must switch from GCC to Clang 14+ (mandatory for Android 12+ kernels), and build scripts need substantial updates.

Key risks include LineageOS 20 kernel source availability (official support for lavender is uncertain), NetHunter patch compatibility with 4.14+, and Android 13 boot chain changes (boot image format v4, SELinux enforcement). Mitigation involves incremental patching, testing in SELinux enforcing mode from day one, using aircrack-ng maintained WiFi driver repositories, and building stock kernel first to validate the toolchain before applying NetHunter modifications.

## Key Findings

### Recommended Stack

The Android 13 port requires a complete toolchain and kernel version upgrade from the current Android 10 setup. The kernel must jump from 4.4.234 to 4.14.x or 4.19.x LTS (4.4 is incompatible with Android 13 Binder/Ashmem changes), and the build system must switch from GCC to Clang 14+ (Android standard since 2020). NetHunter patches written for 4.4 will need manual rebasing for the newer kernel APIs.

**Core technologies:**
- **LineageOS 20 kernel for lavender (4.14 or 4.19 LTS)**: Pre-configured for device hardware (camera, fingerprint, WiFi firmware), device tree included — avoids the high-effort CAF (Code Aurora Forum) base approach
- **Clang 14+ toolchain (AOSP prebuilt)**: Mandatory for Android 12+ kernels, provides CFI/LTO optimizations, superior ARM64 code generation vs GCC
- **NetHunter kernel patches (rebased for 4.14+)**: Core features (monitor mode, packet injection, HID gadget) require API updates for cfg80211/mac80211 changes, USB gadget configfs path changes
- **WiFi drivers (aircrack-ng repos)**: RTL8188EUS, RTL8812AU from aircrack-ng maintained repos (actively support 4.14+), ath9k_htc from mainline kernel
- **AnyKernel3 with boot v4 format**: Packaging updates for Android 13 boot image format, vendor module paths (`/vendor/lib/modules/`)

**Critical unknown**: LineageOS 20 official support for lavender is discontinued as of 2025. Community builds exist but kernel source location and version are uncertain. This is the highest-risk dependency for the entire project.

### Expected Features

A complete NetHunter port requires 7 table-stakes features without which the port is functionally useless. Research identified a critical gap in the current Android 10 defconfig: Bluetooth attack support is disabled (`CONFIG_BT_BNEP=n`, `CONFIG_BT_HIDP=n`), explaining previous BT attack failures.

**Must have (table stakes):**
- **WiFi Monitor Mode & Packet Injection** — Foundation for 70%+ of NetHunter tools (aircrack-ng, Kismet, Wireshark). Requires `CONFIG_MAC80211`, `CONFIG_CFG80211_WEXT`, external USB WiFi adapter support (internal ATH10K crashes)
- **HID Attacks (BadUSB/DuckyScript)** — Signature NetHunter feature, emulate USB keyboard/mouse. Requires `CONFIG_USB_CONFIGFS_F_HID`, USB gadget configfs (paths changed in Android 13)
- **Bluetooth Attacks (BadBT/RFCOMM)** — Requires enabling `CONFIG_BT_BNEP`, `CONFIG_BT_HIDP` (currently disabled), BLE fuzzing, RFCOMM shells
- **External USB WiFi Adapter Support** — RTL8188EUS, RTL8812AU, ath9k_htc drivers. Primary WiFi attack method since internal chip is unstable
- **Chroot Environment (Kalifs)** — Full Kali Linux ARM64 filesystem. NetHunter IS the chroot — without it, just a kernel with no tools
- **Packet Capture & Sniffing** — Raw packet capture (tcpdump, nmap) via `CONFIG_PACKET`, `CONFIG_TUN`, `CONFIG_BRIDGE`
- **Root Access (Magisk Compatibility)** — Foundation for all other features. Must preserve Magisk after kernel flash, requires `CONFIG_OVERLAY_FS`

**Should have (competitive):**
- **NFS Network Booting** — Share kalifs across devices (`CONFIG_NFS_FS`, `CONFIG_NFS_V3`, `CONFIG_NFS_V4`)
- **Advanced Netfilter (MITM)** — Full iptables for mitmproxy, bettercap, ARP spoofing
- **USB Ethernet Gadget (RNDIS/NCM)** — Phone as network gateway, MITM via USB connection
- **Custom Kernel Optimizations** — CPU governor tuning for intensive pentesting operations

**Defer (v2+):**
- Internal WiFi monitor mode (ATH10K remoteproc crash requires kernel driver rewrite)

### Architecture Approach

A NetHunter port consists of four major components with the custom kernel as the foundation layer. Porting from Android 10 to Android 13 introduces significant changes in the boot chain (boot image format v4 vs v2), partition layout (vendor_boot separation on some devices), and system integration (Magisk 25+ required, stricter SELinux, scoped storage impact on chroot).

**Major components:**
1. **Custom Kernel (Foundation Layer)** — Modified Linux kernel enabling all attack capabilities. Compiled from kernel source, flashed to boot partition. Interfaces: nl80211 (WiFi), configfs (USB gadget), HCI (Bluetooth)
2. **NetHunter Android App (Orchestration Layer)** — User interface for managing attacks and chroot. Requires root access, Android 13 scoped storage compatibility. Interfaces: shell commands to chroot, kernel sysfs/configfs, Magisk su
3. **Kalifs Chroot (Tooling Layer)** — Full Kali Linux ARM64 filesystem with 2000+ pentesting tools at `/data/local/nhsystem/kalifs/`. ~4-10GB storage. Interfaces: bind mounts to `/sdcard`, network namespace sharing
4. **NetHunter Installer (Packaging Layer)** — Recovery-flashable ZIP combining all components. Flashed via OrangeFox/TWRP recovery. Interfaces: Edify/shell updater-script, boot image manipulation

**Build strategy:** Build AnyKernel3 kernel-only package first (50-100MB, fast iteration for testing), then create full installer with kalifs (500MB-10GB) once kernel is validated.

**Critical integration risks:** Kernel to Android 13 boot chain (HIGH), NetHunter patches to 4.14/4.19 kernel (HIGH), WiFi drivers to new kernel (MEDIUM), Magisk to custom kernel (LOW).

### Critical Pitfalls

Research identified 9 critical and high-priority pitfalls, most stemming from three root causes: using the wrong kernel base, ignoring SELinux enforcement, and assuming Android 10 paths/APIs still work on Android 13.

1. **Kernel Version Mismatch (GKI vs Legacy)** — Most projects fail by trying to use kernel 4.4 on Android 13 or upgrading to mainline 5.x+. Android 13 on SDM660 expects 4.14+ but NOT GKI 2.0. Prevention: Use exact LOS 20 kernel source, verify with stock kernel boot first, do NOT try to upgrade 4.4.234.
2. **SELinux Policy Incompatibility** — Projects disable SELinux (`setenforce 0`) to "make things work" instead of fixing policies. Prevention: Stay in enforcing mode from day one, use Magisk sepolicy injection for targeted exceptions, never ship permissive kernel.
3. **USB Gadget ConfigFS Structure Changes** — USB gadget paths and initialization changed between Android 10 and 13, HID attacks fail silently. Prevention: Map actual ConfigFS structure on stock LOS 20 first, update NetHunter init scripts to match Android 13 paths.
4. **WiFi Driver Monitor Mode Regression** — Drivers from 4.4 break on 4.14+ due to cfg80211/mac80211 API changes. Prevention: Use aircrack-ng maintained repos (not old forks), test each adapter individually, verify monitor mode AND injection.
5. **Bluetooth Attack Stack Incomplete** — Android 13 uses different BT HAL (AIDL vs HIDL), kernel BT support may work for pairing but NetHunter tools need lower-level access. Prevention: Enable ALL BT kernel configs (`BT_BNEP`, `BT_HIDP`, `BT_RFCOMM`, `BT_RFCOMM_TTY`), test full stack on stock kernel before patches.

## Implications for Roadmap

Based on research, the port naturally divides into 5 phases following a strict dependency chain: kernel foundation, NetHunter kernel modifications, external driver integration, packaging, and full system integration.

### Phase 1: Kernel Source & Build Environment
**Rationale:** Foundation for everything else. Must validate LineageOS 20 kernel source availability and establish working Clang 14+ build pipeline before attempting any NetHunter modifications. Addresses Pitfall #1 (kernel version mismatch) and Pitfall #9 (toolchain skew).
**Delivers:** Stock LOS 20 kernel builds and boots successfully, Docker build environment with Clang 14+, extracted stock kernel version string for vendor module compatibility.
**Addresses:** Root Access feature (Magisk compatibility validation).
**Avoids:** Kernel version mismatch (building on wrong base), vendor module ABI incompatibility (wrong version string).

### Phase 2: NetHunter Kernel Patches
**Rationale:** Core NetHunter functionality. Apply patches incrementally (not all at once) to identify API compatibility issues early. Must enable BT_BNEP/BT_HIDP from day one and test in SELinux enforcing mode. Depends on Phase 1 (working kernel build environment).
**Delivers:** NetHunter-patched kernel with WiFi monitor mode configs, HID gadget support, Bluetooth attack support, custom lavender-nethunter-a13_defconfig.
**Implements:** Custom Kernel (Foundation Layer) from architecture.
**Addresses:** WiFi Monitor Mode, HID Attacks, Bluetooth Attacks, Packet Capture features.
**Avoids:** SELinux policy incompatibility (test in enforcing), Bluetooth attack stack incomplete (enable BT_BNEP/BT_HIDP), NetHunter patch conflicts (incremental application).

### Phase 3: External WiFi Drivers
**Rationale:** WiFi attacks are foundation of NetHunter value proposition. External USB adapters via OTG are primary attack method since internal ATH10K is unstable. Drivers must be built as loadable modules for flexibility. Depends on Phase 2 (kernel with NetHunter patches compiles).
**Delivers:** RTL8188EUS (TL-WN722N v2/v3), ath9k_htc (TL-WN722N v1), RTL8812AU (5GHz adapters) drivers as loadable .ko modules.
**Uses:** aircrack-ng maintained driver repos (from stack), cfg80211/mac80211 APIs (from Phase 2).
**Addresses:** External USB WiFi Adapter Support feature.
**Avoids:** WiFi driver monitor mode regression (use aircrack-ng repos, test individually).

### Phase 4: AnyKernel3 Packaging
**Rationale:** Package kernel + modules into flashable ZIP for testing. Fast iteration during development vs full NetHunter installer. Must handle Android 13 boot image format v4 and lavender-specific device detection. Depends on Phase 2 + 3 (compiled kernel + modules).
**Delivers:** Flashable kernel ZIP (~50-100MB), AnyKernel3 script configured for lavender + Android 13, module installation to correct paths.
**Uses:** AnyKernel3 with boot v4 format (from stack).
**Avoids:** AnyKernel3 device detection mismatch (update device identifiers), wrong partition flash.

### Phase 5: Full NetHunter Integration
**Rationale:** System-level integration testing. NetHunter app, kalifs chroot, init scripts, SELinux policies via Magisk. All attack vectors must work in SELinux enforcing mode. Depends on Phase 4 (bootable custom kernel).
**Delivers:** Complete NetHunter installer ZIP with kalifs, NetHunter app compatibility verified, init.nethunter.rc for Android 13, SELinux policy exceptions via Magisk.
**Implements:** NetHunter Android App (Orchestration Layer), Kalifs Chroot (Tooling Layer), NetHunter Installer (Packaging Layer) from architecture.
**Addresses:** Chroot Environment feature, all differentiators (NFS, MITM, USB Ethernet).
**Avoids:** USB gadget configfs structure changes (map paths first), SELinux policy incompatibility (enforcing mode validation).

### Phase Ordering Rationale

- **Phase 1 before everything:** Cannot proceed without kernel source and working build environment. This is a hard blocker — if LOS 20 kernel source is unavailable, the entire project pivots to CAF base (high effort).
- **Phase 2 before drivers:** NetHunter patches modify core kernel subsystems (cfg80211, USB gadget, Bluetooth). Drivers built against unpatched kernel may not support NetHunter features even if they compile.
- **Phase 3 before packaging:** AnyKernel3 must install all modules to correct paths. Need finalized module list from driver builds.
- **Phase 4 before integration:** Fast iteration on kernel-only package validates boot chain, Magisk compatibility, basic kernel functionality before adding complexity of full NetHunter system.
- **Incremental validation:** Each phase has concrete validation criteria. Failures caught early (e.g., kernel won't boot, Magisk lost) before investing in later phases.

### Research Flags

Phases likely needing deeper research during planning:
- **Phase 1:** HIGH need for research-phase — kernel source location uncertain, must investigate LOS 20 community builds, verify kernel version expectations, document CAF fallback plan.
- **Phase 2:** MEDIUM need for research-phase — NetHunter patch API compatibility unknowns, may need to investigate cfg80211/mac80211 API changes, USB gadget configfs structure on Android 13.
- **Phase 5:** MEDIUM need for research-phase — Android 13 scoped storage impact on chroot, Magisk 25+ SELinux policy injection mechanism changes.

Phases with standard patterns (skip research-phase):
- **Phase 3:** Drivers have well-documented build process, aircrack-ng repos provide clear instructions, standard kernel module compilation.
- **Phase 4:** AnyKernel3 usage is well-documented, standard recovery flashable ZIP structure, many examples for lavender available.

## Confidence Assessment

| Area | Confidence | Notes |
|------|------------|-------|
| Stack | MEDIUM (70%) | Toolchain and driver sources well-defined, but LOS 20 kernel source availability uncertain (critical blocker) |
| Features | HIGH (90%) | Features well-understood from Android 10 port, gaps identified (BT_BNEP/BT_HIDP), validation criteria clear |
| Architecture | HIGH (85%) | Component structure unchanged from Android 10, Android 13 integration points documented, boot chain changes known |
| Pitfalls | HIGH (85%) | Pitfalls derived from documented common failures, prevention strategies actionable, phase-specific risks mapped |

**Overall confidence:** MEDIUM (70%)

Confidence limited by single critical unknown: LineageOS 20 kernel source availability for lavender. If source is available at expected location (github.com/xiaomi-sdm660-devs/android_kernel_xiaomi_sdm660 branch lineage-20.0), confidence increases to HIGH (85%). If source is unavailable, project must pivot to CAF base (high effort, confidence drops to LOW 40%).

### Gaps to Address

Areas where research was inconclusive or needs validation during implementation:

- **LOS 20 kernel source for lavender**: Research assumes community builds exist with accessible source. Must verify github.com/xiaomi-sdm660-devs or github.com/LineageOS have lineage-20.0 branch before committing to this approach. If not found within Phase 1, immediately pivot to CAF base + device tree backport strategy.
- **Actual USB gadget configfs paths on Android 13**: Research describes likely changes (`/config/usb_gadget/g1/`) but exact structure needs mapping on stock LOS 20. Phase 2 planning must include manual exploration of configfs on booted stock ROM.
- **NetHunter app Android 13 compatibility**: Research assumes NetHunter app supports Android 13 (it's actively maintained), but Redmi Note 7 specific quirks (camera variants, device detection) need testing. Phase 5 should include app compatibility validation early.
- **Extent of NetHunter patch rebase effort**: Research identifies API changes but cannot quantify how many patches will apply cleanly vs need manual resolution. Phase 2 execution must track patch application success rate and adapt timeline accordingly.
- **Magisk 25+ policy injection mechanism**: Research notes SELinux policy mechanism changed for Android 13 but doesn't detail new approach. Phase 5 planning needs Magisk 25+ documentation review for policy injection patterns.

## Sources

### Primary (HIGH confidence)
- AOSP Kernel Build documentation (source.android.com/docs/core/architecture/kernel/building) — Android 13 kernel requirements, Clang toolchain, boot image formats
- Offensive Security kali-nethunter-kernel repository (github.com/offensive-security/kali-nethunter-kernel) — NetHunter patches, kernel configs, driver integration
- aircrack-ng driver repositories (github.com/aircrack-ng/rtl8188eus, github.com/aircrack-ng/rtl8812au) — WiFi driver monitor mode support for kernel 4.14+
- AnyKernel3 repository (github.com/osm0sis/AnyKernel3) — Packaging format, Android 13 boot image handling

### Secondary (MEDIUM confidence)
- XDA Redmi Note 7 forums (forum.xda-developers.com/c/xiaomi-redmi-note-7.8443/) — Community build reports, device quirks (camera variants, WiFi firmware), LOS 20 availability discussions
- xiaomi-sdm660-devs GitHub organization (github.com/xiaomi-sdm660-devs) — Expected kernel source location, device tree repositories
- Existing project CLAUDE.md and build scripts — Android 10 defconfig analysis (BT_BNEP/BT_HIDP gap), current toolchain setup (GCC), AnyKernel3 configuration

### Tertiary (LOW confidence)
- Code Aurora Forum (git.codelinaro.org) SDM660 kernel availability — Fallback option if LOS 20 source unavailable, effort estimates based on typical CAF porting projects
- Magisk documentation — Android 13 SELinux policy injection mechanism (needs verification)
- Android 13 scoped storage changes — Impact on chroot file access (needs testing)

---
*Research completed: 2026-02-08*
*Ready for roadmap: yes*
