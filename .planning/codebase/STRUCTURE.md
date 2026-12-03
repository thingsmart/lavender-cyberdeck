# Codebase Structure

**Analysis Date:** 2026-02-08

## Directory Layout

```
Kali_Nethunter_Redmi-Note-7/
├── build_kernel_phase4.sh              # Docker-based build orchestrator
├── build_kernel_phase4_macos.sh        # macOS native build orchestrator
├── build_in_docker_auto.sh             # Quick Docker build (perf config)
├── BUILD_STATUS.md                     # Build tracking document
├── CLAUDE.md                           # Project instructions for Claude Code
├── .planning/                          # GSD planning documents
│   └── codebase/                       # Codebase analysis (this file)
├── scripts/                            # Earlier-phase build utilities
│   ├── setup-environment.sh            # Linux build env setup
│   ├── configure-kernel.sh             # NetHunter config merger
│   ├── build-kernel.sh                 # Generic kernel build script
│   └── sync-sources.sh                 # Source sync placeholder
├── Kernel/                             # Kernel source and reference builds
│   ├── KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/  # Main kernel source
│   └── Kern_02-24-kernel-nethunter-20201113-lavender-oldcam-ten/         # Reference pre-built
├── anykernel3-template/                # AnyKernel3 flasher template
│   ├── META-INF/com/google/android/    # Recovery updater-binary + script
│   ├── tools/                          # AnyKernel3 core scripts
│   └── anykernel.sh                    # Device-specific flash config (OnePlus default)
├── kali_dev/                           # NetHunter official build system
│   └── kali-nethunter-kernel/          # Kali's kernel builder
│       ├── build.sh                    # Official NetHunter build script
│       ├── config                      # Toolchain and environment config
│       ├── patches/                    # Kernel patches by version (3.10, 4.04, 4.14, 4.19)
│       ├── anykernel3/                 # NetHunter's AnyKernel3 variant
│       └── tools/                      # DTB tools and utilities
├── out/                                # Build output directory (gitignored)
│   ├── Image.gz-dtb-YYYYMMDD           # Compiled kernel image
│   ├── nethunter-kernel-lavender-*.zip # Flashable package
│   ├── BUILD_INFO_*.txt                # Build metadata
│   └── anykernel3-lavender/            # Staging for ZIP creation
├── Setup/                              # Recovery and platform tools
│   ├── OrangeFox-lavender-stable@R11.1_5_A12/  # Custom recovery image
│   └── platform-tools_r34.0.5-linux/   # ADB and fastboot
├── ROM/                                # Base ROM files
│   └── LavenderOOS*.zip                # OnePlus 7 OxygenOS (reference only)
├── Post/                               # Post-install utilities
│   ├── Magisk-v25.2.zip                # Root framework
│   ├── nh-magisk-wifi-firmware-*.zip   # WiFi firmware modules
│   └── *.apk                           # NetHunter companion apps
├── docs/                               # Technical documentation
├── App_and_functions/                  # Additional utilities
├── nethunter-2024.1-generic-arm64-kalifs-full.zip  # Full NetHunter installer with kalifs
└── lineage-kek-17.1-20201025-UNOFFICIAL-lavender.zip  # LineageOS 17.1 base ROM
```

## Directory Purposes

**Root Level:**
- Purpose: Build orchestration scripts and project documentation
- Contains: Phase 4 build scripts (Docker/macOS), project README, Claude instructions
- Key files: `build_kernel_phase4.sh`, `build_kernel_phase4_macos.sh`, `CLAUDE.md`

**scripts/**
- Purpose: Earlier-phase build utilities (Phases 1-3 in workflow)
- Contains: Environment setup, kernel configuration, generic build scripts
- Key files: `configure-kernel.sh` (NetHunter config application), `setup-environment.sh`

**Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/**
- Purpose: Main kernel source tree (Team-420 v3.5, Linux 4.4.234)
- Contains: Standard Linux kernel structure (arch/, drivers/, net/, fs/, etc.), defconfig files, Makefile
- Key files: `Makefile`, `arch/arm64/configs/lavender-nethunter_defconfig`, `arch/arm64/boot/dts/` (device trees)

**Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/out/**
- Purpose: Kernel build output directory (created during compilation)
- Contains: Compiled objects, kernel image, modules, build logs
- Key files: `.config`, `arch/arm64/boot/Image.gz-dtb`, `modules/lib/modules/`, `kernel_build.log`

**Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/arch/arm64/configs/**
- Purpose: Device-specific kernel configuration files
- Contains: Defconfig variants for lavender (stock, perf, NetHunter-patched)
- Key files: `lavender-nethunter_defconfig`, `lavender-perf_defconfig`, `lavender_stock-defconfig`

**Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/drivers/**
- Purpose: Kernel device drivers (block, char, net, usb, bluetooth, etc.)
- Contains: Built-in and loadable module sources, WiFi driver integration points
- Key files: `drivers/net/wireless/` (WiFi chipset drivers), `drivers/usb/gadget/` (HID support)

**Kernel/Kern_02-24-kernel-nethunter-20201113-lavender-oldcam-ten/**
- Purpose: Reference pre-built NetHunter kernel (extracted from flashable ZIP)
- Contains: boot.img, Image.gz-dtb, modules tree, firmware files, AnyKernel3 scripts
- Key files: `Image.gz-dtb`, `modules/system_root/lib/modules/4.4.241-*/`, `anykernel.sh`

**anykernel3-template/**
- Purpose: AnyKernel3 flasher framework template
- Contains: Recovery updater-binary, flash scripts, tools (busybox, magiskboot, etc.)
- Key files: `META-INF/com/google/android/update-binary`, `anykernel.sh`, `tools/ak3-core.sh`

**anykernel3-template/META-INF/com/google/android/**
- Purpose: Android recovery update package structure
- Contains: Updater binary (recovery-executable), updater-script (commands)
- Key files: `update-binary`, `updater-script`

**anykernel3-template/tools/**
- Purpose: AnyKernel3 utilities for boot image manipulation
- Contains: Busybox, magiskboot, AnyKernel3 core functions
- Key files: `ak3-core.sh` (shell functions for dump_boot/write_boot)

**kali_dev/kali-nethunter-kernel/**
- Purpose: Official Kali NetHunter kernel build system
- Contains: Kali's build scripts, patches, toolchain configs, AnyKernel3 variant
- Key files: `build.sh`, `config`, `patches/4.04/` (NetHunter kernel patches for Linux 4.4)

**kali_dev/kali-nethunter-kernel/patches/**
- Purpose: Kernel version-specific NetHunter patches
- Contains: Subdirectories per kernel version (3.04, 3.10, 4.04, 4.09, 4.14, 4.19)
- Key files: Patch files organized by kernel version (lavender uses 4.04 patches for Linux 4.4.234)

**kali_dev/kali-nethunter-kernel/anykernel3/**
- Purpose: NetHunter-specific AnyKernel3 template with boot-patcher integration
- Contains: Modified AnyKernel3 with NetHunter boot-patcher.sh
- Key files: `boot-patcher.sh`, `anykernel.sh`

**out/**
- Purpose: Top-level build artifacts directory (created by Phase 4 scripts)
- Contains: Final kernel image, flashable ZIP, build info, staging directories
- Key files: `Image.gz-dtb-YYYYMMDD`, `nethunter-kernel-lavender-v1.0-*.zip`, `BUILD_INFO_*.txt`

**Setup/**
- Purpose: Device setup prerequisites (recovery, ADB tools)
- Contains: OrangeFox recovery flashable ZIP, Android platform-tools
- Key files: `OrangeFox-lavender-stable@R11.1_5_A12/` (recovery image)

**ROM/**
- Purpose: Base ROM storage (LineageOS 17.1 for lavender)
- Contains: Flashable ROM ZIPs
- Key files: Reference ROM (LavenderOOS for OnePlus 7 - NOT for this device, directory mostly empty)

**Post/**
- Purpose: Post-kernel-install utilities (Magisk, WiFi firmware, apps)
- Contains: Magisk framework, NetHunter WiFi firmware modules, companion APKs
- Key files: `Magisk-v25.2.zip`, `nh-magisk-wifi-firmware-2.0.3.zip`, NetHunter app APKs

**docs/**
- Purpose: Project documentation and technical reports
- Contains: Build guides, technical analysis PDFs
- Key files: Technical report documents

**.planning/codebase/**
- Purpose: GSD codebase analysis documents
- Contains: ARCHITECTURE.md, STRUCTURE.md (this file), STACK.md, INTEGRATIONS.md, etc.
- Key files: Generated by `/gsd:map-codebase` command

## Key File Locations

**Entry Points:**
- `build_kernel_phase4.sh`: Docker-based build (macOS + Docker)
- `build_kernel_phase4_macos.sh`: macOS native build
- `build_in_docker_auto.sh`: Quick Docker build (non-NetHunter config)
- `kali_dev/kali-nethunter-kernel/build.sh`: Official Kali NetHunter builder

**Configuration:**
- `Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/arch/arm64/configs/lavender-nethunter_defconfig`: NetHunter kernel config
- `Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/arch/arm64/configs/lavender-perf_defconfig`: Performance-optimized base config
- `kali_dev/kali-nethunter-kernel/config`: Kali toolchain configuration
- `Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/out/.config`: Active kernel configuration (generated)

**Core Logic:**
- `Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/Makefile`: Top-level kernel build Makefile
- `Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/arch/arm64/Makefile`: ARM64 architecture-specific build rules
- `anykernel3-template/anykernel.sh`: Recovery flash script (device detection, boot image patching)
- `scripts/configure-kernel.sh`: NetHunter configuration application logic

**Testing:**
- No automated test suite present
- Verification: build scripts include post-build verification steps (file size, module count, ZIP integrity)

## Naming Conventions

**Files:**
- Build scripts: `build_*_phase*.sh` (e.g., `build_kernel_phase4.sh`)
- Configuration scripts: `*-kernel.sh`, `setup-*.sh` (e.g., `configure-kernel.sh`)
- Defconfig files: `<device>-<variant>_defconfig` (e.g., `lavender-nethunter_defconfig`)
- Kernel logs: `*_build.log`, `BUILD_INFO_*.txt` with date stamps
- Flashable packages: `nethunter-kernel-<device>-<version>.zip`

**Directories:**
- Kernel source: lowercase with hyphens: `android_kernel_xiaomi_lavender-Nethunter-v3.5`
- Reference builds: descriptive with dates: `Kern_02-24-kernel-nethunter-20201113-lavender-oldcam-ten`
- Output directories: lowercase: `out/`, `scripts/`
- Proper nouns preserved: `Kernel/`, `Setup/`, `ROM/`, `Post/`

## Where to Add New Code

**New WiFi Driver Module:**
- Primary code: `Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/drivers/net/wireless/<vendor>/`
- Kconfig: Update `drivers/net/wireless/<vendor>/Kconfig` to include new driver
- Makefile: Update `drivers/net/wireless/<vendor>/Makefile` with build rules
- Defconfig: Add `CONFIG_<DRIVER>=m` to `arch/arm64/configs/lavender-nethunter_defconfig`
- Tests: Verify module compiles, appears in `out/modules/lib/modules/`, loaded on device with `lsmod`

**New Build Script Variant:**
- Implementation: Create `build_kernel_phase4_<variant>.sh` in root directory
- Follow pattern: Use task group functions, color-coded output, verification steps
- Environment: Set `ARCH=arm64`, `CROSS_COMPILE`, source kernel directory
- Output: Write to `out/` directory, create timestamped logs

**NetHunter Configuration Additions:**
- Kernel options: Add to `scripts/configure-kernel.sh` in `nethunter_additions.config` heredoc
- Merge: Script uses `scripts/kconfig/merge_config.sh` to apply changes
- Validation: Add required options to `verify_configuration()` function's `required_options` array

**AnyKernel3 Customization:**
- Device-specific changes: Modify `anykernel.sh` in build scripts (embedded heredoc, lines 310-352 in `build_kernel_phase4.sh`)
- Global template changes: Edit `anykernel3-template/anykernel.sh` (WARNING: gets overwritten by build scripts)
- Add ramdisk patches: Create files in `anykernel3-template/ramdisk-patch/`

**New Kernel Patch:**
- Patch files: Add to `kali_dev/kali-nethunter-kernel/patches/4.04/` (Linux 4.4 kernel)
- Application: Kali build.sh applies patches automatically; for custom builds, apply manually with `git apply` or `patch -p1`

## Utilities

**Shared helpers:**
- `anykernel3-template/tools/busybox`: BusyBox utilities for recovery environment
- `anykernel3-template/tools/ak3-core.sh`: AnyKernel3 shell functions (dump_boot, write_boot, patch_fstab, etc.)
- `kali_dev/kali-nethunter-kernel/tools/dtbToolCM`: Device tree blob compiler tool

## Special Directories

**out/**
- Purpose: Kernel build output and staging
- Generated: Yes (by `make O=out`)
- Committed: No (gitignored)

**Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/out/**
- Purpose: Kernel compilation output (objects, modules, image)
- Generated: Yes (during kernel build)
- Committed: No (excluded from version control)

**.planning/**
- Purpose: GSD project planning and codebase analysis
- Generated: Yes (by GSD commands)
- Committed: Yes (planning artifacts)

**anykernel3-template/modules/**
- Purpose: Placeholder for kernel modules in AnyKernel3 template
- Generated: No (empty template structure)
- Committed: Yes (directory structure)

**out/anykernel3-lavender/modules/**
- Purpose: Modules staging for flashable ZIP creation
- Generated: Yes (by build scripts, populated with compiled modules)
- Committed: No (build artifact)

**Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/drivers/aircrack/**
- Purpose: External WiFi drivers for monitor mode and injection
- Generated: No (sourced from external repositories, currently incomplete)
- Committed: Partial (rtl8188eu, rtl8192eu present but rtl8812au directory empty)

---

*Structure analysis: 2026-02-08*
