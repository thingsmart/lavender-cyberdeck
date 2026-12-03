# Technology Stack

**Analysis Date:** 2026-02-08

## Languages

**Primary:**
- C - Linux kernel 4.4.234 source code
- Shell (Bash) - Build orchestration, automation scripts

**Secondary:**
- Python 3 - Build environment setup utilities (referenced in `scripts/setup-environment.sh`)
- Makefile - Kernel build system (GNU Make)

## Runtime

**Environment:**
- Linux Kernel 4.4.234 (Team-420 v3.5 base)
- Android 10 (LineageOS 17.1)
- Target Device: Xiaomi Redmi Note 7 (codename: lavender)
- SoC: Qualcomm Snapdragon 660 (SDM660)
- Architecture: ARM64 (aarch64)

**Build Environments:**
- macOS Darwin (development host) - Uses Docker or native Homebrew toolchain
- Docker Container: ubuntu:22.04 (for Linux-based builds on macOS)
- Linux (native build environment) - Ubuntu 20.04+ recommended

**Package Manager:**
- Not applicable (kernel project, no package.json/requirements.txt)
- Homebrew (macOS only) - For installing native cross-compiler
- apt (Ubuntu/Debian) - For Docker container dependencies

## Frameworks

**Core:**
- Linux Kernel 4.4.234 - Base kernel version (fixed, do NOT upgrade)
- Team-420 Kernel v3.5 - Xiaomi lavender-specific kernel base
- Kali NetHunter Patches - WiFi monitor mode, packet injection, HID support
- AnyKernel3 - Flashable ZIP packaging framework

**Testing:**
- None detected - No automated test framework in use

**Build/Dev:**
- GNU Make - Kernel build system
- Docker 20+ - Containerized build environment for macOS
- AnyKernel3 - Boot image patcher and flashable ZIP creator
- ccache - Build cache (configured in `scripts/setup-environment.sh`)

## Key Dependencies

**Critical:**
- gcc-aarch64-linux-gnu - ARM64 cross-compiler (Ubuntu/Docker)
- gcc-arm-linux-gnueabihf - ARM32 cross-compiler (for 32-bit compatibility)
- aarch64-unknown-linux-gnu-gcc - ARM64 cross-compiler (Homebrew/macOS)
- build-essential - Core build tools (gcc, make, etc.)
- bc - Required for kernel scripts
- bison - Parser generator for kernel
- flex - Lexical analyzer for kernel
- libssl-dev - OpenSSL development headers
- libncurses-dev - For kernel menuconfig

**Infrastructure:**
- device-tree-compiler (dtc) - Device tree blob compilation
- kmod - Kernel module utilities
- cpio - For initramfs/ramdisk manipulation
- zip/unzip - For AnyKernel3 package creation
- ccache - Compilation cache for faster rebuilds

**WiFi Drivers (in-tree):**
- rtl8188eus - Realtek RTL8188EUS driver at `drivers/aircrack/rtl8188eus/`
- rtl8192eu - Realtek RTL8192EU driver at `drivers/aircrack/rtl8192eu/`
- rtl8188fu - Realtek RTL8188FU driver at `drivers/aircrack/rtl8188fu/`
- rtl8812au - Realtek RTL8812AU driver at `drivers/aircrack/rtl8812au/` (empty directory)

## Configuration

**Environment:**
- Docker-based builds use inline environment variables in Docker run scripts
- macOS native builds export environment variables in shell scripts
- Required environment variables:
  - `ARCH=arm64`
  - `SUBARCH=arm64`
  - `CROSS_COMPILE=aarch64-linux-gnu-` (Docker) or `aarch64-unknown-linux-gnu-` (macOS)
  - `CROSS_COMPILE_ARM32=arm-linux-gnueabihf-`
  - `KBUILD_BUILD_USER=nethunter`
  - `KBUILD_BUILD_HOST=lavender`

**Build:**
- Kernel defconfig: `arch/arm64/configs/lavender-nethunter_defconfig` (custom NetHunter configuration)
- Alternative: `arch/arm64/configs/lavender-perf_defconfig` (used by `build_in_docker_auto.sh`)
- Build output directory: `out/` (O=out in make commands)
- Kernel configuration: `out/.config` (generated from defconfig)
- Device tree: Compiled inline with kernel as `Image.gz-dtb`

**Critical Kernel Configs:**
- `CONFIG_LOCALVERSION="-Team420-Nethunter-V3.2"`
- `CONFIG_DEFAULT_HOSTNAME="kali"`
- `CONFIG_CFG80211=y` - Wireless configuration API
- `CONFIG_CFG80211_WEXT=y` - Wireless extensions for monitor mode
- `CONFIG_MAC80211=y` - WiFi stack
- `CONFIG_BT_BREDR=y`, `CONFIG_BT_RFCOMM=y` - Bluetooth support
- `CONFIG_BT_BNEP=y` - Bluetooth network encapsulation (commented out, needs enabling)
- `CONFIG_BT_HIDP=y` - Bluetooth HID (commented out, needs enabling)
- `CONFIG_USB_CONFIGFS_F_HID` - USB HID gadget for HID attacks
- `CONFIG_NFS_FS` - NFS filesystem support
- WiFi driver modules: RTL8188EU, RT2800USB, etc.

## Platform Requirements

**Development:**
- macOS (Darwin) - Requires Docker Desktop OR Homebrew with `aarch64-unknown-linux-gnu-gcc`
- Linux (Ubuntu 20.04+) - Native build support with apt packages
- Minimum 50GB disk space (ccache configured for 50GB)
- Minimum 14GB RAM recommended
- Multi-core CPU (build scripts use all available cores via `$(nproc)` or `sysctl -n hw.ncpu`)

**Production:**
- Deployment target: Xiaomi Redmi Note 7 (lavender)
- Android 10 (LineageOS 17.1 recommended: `lineage-kek-17.1-20201025-UNOFFICIAL-lavender.zip`)
- Custom Recovery: OrangeFox R11.1 (`OrangeFox-lavender-stable@R11.1_5_A12.zip`) or TWRP
- Unlocked bootloader
- Boot partition: `/dev/block/bootdevice/by-name/boot`
- Non-A/B partition scheme (`is_slot_device=0`)

---

*Stack analysis: 2026-02-08*
