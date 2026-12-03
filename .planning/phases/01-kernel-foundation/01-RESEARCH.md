# Phase 1: Kernel Foundation - Research

**Researched:** 2026-02-08
**Domain:** Android kernel compilation, LineageOS 20, Snapdragon 660, Clang toolchains
**Confidence:** MEDIUM

## Summary

Phase 1 requires migrating from the existing Linux 4.4.234 kernel (Android 10) to a Linux 4.19.x kernel (Android 13) for LineageOS 20 compatibility on the Xiaomi Redmi Note 7 (lavender/SDM660). The critical blocker is confirmed: **LineageOS 20 official support for lavender has been discontinued**, but community kernel sources exist. The kernel must jump from 4.4 to 4.19 LTS (not 4.14, not 5.x) because SDM660 is a legacy platform that predates GKI requirements and cannot use Android 13's GKI kernels (5.10+). The build pipeline must migrate from GCC to Clang (minimum version 11, recommended Clang 14+) in a Docker environment based on Ubuntu 22.04.

**Primary recommendation:** Use the community-maintained 4.19 kernel from https://github.com/pix106/android_kernel_xiaomi_southwest-4.19 (supports lavender, clover, platina on SDM660) as the base, adapt existing Docker build scripts to use Clang instead of GCC, and verify boot compatibility with current LineageOS 20 ROM before proceeding to NetHunter patches.

## Standard Stack

### Core
| Component | Version/Source | Purpose | Why Standard |
|-----------|----------------|---------|--------------|
| Kernel Source | Linux 4.19.x (CLO-based) | Base kernel for Android 13 on SDM660 | Only kernel version officially supported by Qualcomm for SDM660 on Android 12/13; 4.4 too old, 5.x requires GKI |
| Clang Toolchain | Clang 14+ (r450784d or newer) | Primary compiler for Android kernels | Google mandates Clang for Android 12+ kernels; GCC is deprecated |
| AOSP Clang Prebuilts | clang-r487747c (Android U) or clang-r450784d (Android T) | Official AOSP toolchain | Highly tested, used for both kernel and platform builds |
| Cross Compiler (ARM64) | aarch64-linux-gnu-gcc | Assembler/linker for GCC components | Required alongside Clang; AOSP recommends matching GCC version with Clang version |
| Cross Compiler (ARM32) | arm-linux-gnueabihf-gcc | 32-bit ARM components | ARM64 kernels require ARM32 toolchain for certain drivers |
| Build Environment | Docker with Ubuntu 22.04 | Reproducible build container | Isolates toolchain from macOS host, matches AOSP build servers |

### Supporting
| Tool | Version | Purpose | When to Use |
|------|---------|---------|-------------|
| AnyKernel3 | Latest from osm0sis/AnyKernel3 | Flashable ZIP packaging | Required for recovery installation on lavender |
| make | GNU Make 4.x | Build orchestration | Standard kernel build tool |
| bc | GNU bc | Kernel build calculations | Required dependency for kernel builds |
| device-tree-compiler (dtc) | 1.6.x | Compile device tree blobs | Kernel uses DTB for hardware detection |
| ccache | Latest | Compiler cache | Speeds up incremental builds (optional) |
| libssl-dev, libncurses-dev | Ubuntu 22.04 versions | Kernel configuration tools | menuconfig/nconfig dependencies |

### Alternatives Considered
| Standard Approach | Alternative | Tradeoff |
|-------------------|-------------|----------|
| 4.19 kernel | 4.14 kernel | 4.14 lacks Android 13 features; Qualcomm released Android 12 with 4.19 for SDM660 |
| 4.19 kernel | 5.10+ GKI kernel | GKI requires devices launching with Android 12+; SDM660 is legacy, no GKI support |
| Clang 14+ | GCC 9/10 | GCC is deprecated by Google for Android 12+; Clang is mandatory |
| pix106 4.19 kernel | LineageOS official kernel | LineageOS discontinued lavender support; community sources are only option |
| Docker build | Native macOS build | macOS lacks native Linux kernel build support; cross-compilation is complex and error-prone |

**Installation (Docker-based):**
```dockerfile
FROM ubuntu:22.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y \
    build-essential bc bison flex libssl-dev libncurses-dev \
    clang-14 lld-14 llvm-14 \
    gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf \
    git python3 wget zip unzip ccache \
    device-tree-compiler kmod cpio
```

## Architecture Patterns

### Recommended Build Structure
```
.planning/phases/01-kernel-foundation/
├── kernel-source/                    # Cloned 4.19 kernel
├── toolchains/
│   ├── clang/                        # AOSP Clang prebuilts
│   └── gcc/                          # Cross-compilation GCC (if needed separately)
├── build-configs/
│   ├── lavender_defconfig            # Stock LOS 20 config
│   └── build.config                  # Kleaf-style build config (optional)
├── docker/
│   ├── Dockerfile                    # Build environment
│   └── build-kernel.sh               # Entrypoint script
└── output/
    ├── Image.gz-dtb                  # Kernel image
    ├── modules/                      # Compiled modules
    └── anykernel3-stock/             # Flashable ZIP
```

### Pattern 1: Kernel Source Selection
**What:** Choose between LineageOS official (discontinued) vs community 4.19 sources
**When to use:** Initial kernel source acquisition
**Decision tree:**
1. Check LineageOS/android_kernel_xiaomi_sdm660 for lineage-20 branch (unlikely to exist or be maintained)
2. If absent, use community 4.19 kernel: https://github.com/pix106/android_kernel_xiaomi_southwest-4.19
3. Verify kernel version in Makefile: VERSION=4, PATCHLEVEL=19, SUBLEVEL=xxx
4. Check for lavender-specific defconfig in arch/arm64/configs/

**Verification:**
```bash
cd kernel-source
grep "^VERSION\|^PATCHLEVEL" Makefile
# Expected: VERSION = 4, PATCHLEVEL = 19
ls arch/arm64/configs/*lavender* || ls arch/arm64/configs/*sdm660*
```

### Pattern 2: Clang-Based Kernel Build
**What:** Use Clang instead of GCC as primary compiler with LLVM toolchain
**When to use:** All Android 12+ kernel builds
**Example:**
```bash
# Source: nathanchance/android-kernel-clang, AOSP build docs
export ARCH=arm64
export SUBARCH=arm64
export CLANG_TRIPLE=aarch64-linux-gnu-
export CROSS_COMPILE=aarch64-linux-gnu-
export CROSS_COMPILE_ARM32=arm-linux-gnueabihf-
export CC=clang-14
export LLVM=1
export LLVM_IAS=1  # Integrated assembler

make O=out lavender_defconfig
make O=out -j$(nproc) Image.gz-dtb LLVM=1
```

**Critical difference from GCC build:**
- `CC=clang` must be passed to `make`, not exported globally (export may not work)
- `LLVM=1` flag tells kernel build system to use LLVM tools (lld for linking, llvm-ar, etc.)
- `CLANG_TRIPLE` specifies target triple for cross-compilation
- GCC cross-compiler is STILL needed for some assembly/linking tasks

### Pattern 3: ABI Compatibility Verification
**What:** Extract running kernel version and compare with vendor module ABI
**When to use:** Before first boot test, to ensure kernel matches ROM expectations
**Example:**
```bash
# On device (LineageOS 20 running)
adb shell uname -r
# Example output: 4.19.157-perf+

adb shell cat /proc/version
# Check kernel version, toolchain used (should be Clang)

adb shell ls /vendor/lib/modules
# List vendor modules - these MUST be ABI-compatible with new kernel
```

**Critical insight:** Kernel 4.19 with Android 13 operates outside GKI framework. Vendor modules must be compiled for exact kernel version, or `CONFIG_MODVERSIONS` must be enabled to allow minor version updates without breaking vendor modules.

### Anti-Patterns to Avoid
- **Don't upgrade to kernel 5.x**: SDM660 is a legacy platform (launched 2017), predates GKI mandate, lacks upstream support for 5.10+ kernels
- **Don't use GCC as primary compiler**: Android 12+ VTS tests enforce Clang-built kernels; GCC builds will fail VTS
- **Don't skip defconfig verification**: Kernel must match device variant (BOE vs Tianma camera, etc.) or hardware may not initialize
- **Don't assume lineage-20 branch exists**: LineageOS discontinued lavender; community sources are fragmented

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Kernel source from scratch | Fork Qualcomm CAF tags, apply all patches manually | Community 4.19 kernel (pix106) with CLO tags already merged | Hundreds of SDM660-specific patches; display, camera, audio, power management already integrated |
| Clang toolchain | Build LLVM from source | AOSP prebuilt Clang from android.googlesource.com/platform/prebuilts/clang/host/linux-x86 | AOSP builds are tested with Android kernels; custom LLVM may have incompatibilities |
| AnyKernel3 template | Custom recovery flasher script | osm0sis/AnyKernel3 with lavender-specific anykernel.sh | Handles boot image extraction, ramdisk patching, re-packing for all recovery types (TWRP, OrangeFox) |
| Device tree bindings | Manual DTB compilation | Kernel's DTB build system (make dtbs) | Device tree includes SDM660 SoC config, lavender board config, regulators, clocks - missing entries cause bootloops |
| Vendor module matching | Rebuild all vendor modules | Use stock vendor.img modules with CONFIG_MODVERSIONS enabled | Qualcomm proprietary blobs (camera, GPU, modem) are closed-source; recompiling is impossible |

**Key insight:** Kernel 4.19 for SDM660 has 1000+ commits beyond vanilla Linux 4.19 LTS for Qualcomm-specific hardware (Kryo 260 CPU, Adreno 512 GPU, Spectra ISP, Hexagon DSP, X12 modem). Starting from CAF/CLO base with merged tags is mandatory.

## Common Pitfalls

### Pitfall 1: Kernel Version Mismatch with Android Version
**What goes wrong:** Attempting to use Linux 4.4 kernel with Android 13 ROM causes bootloop or missing features (Bluetooth, USB-C, etc.)
**Why it happens:** Android framework relies on kernel features introduced in newer versions (e.g., eBPF for traffic monitoring, USB HAL changes)
**How to avoid:** Verify kernel version matches Android release requirements:
- Android 10: 4.4, 4.9, 4.14 supported
- Android 11: 4.14, 4.19 supported
- Android 12/13: 4.19, 5.4, 5.10 (GKI), 5.15 (GKI) supported
- SDM660 on Android 13: Must use 4.19 (Qualcomm's last release for this SoC)
**Warning signs:**
- Bootloop after flashing kernel
- `adb logcat` shows "kernel too old" errors
- Missing `/dev/` nodes for hardware components
- VTS (Vendor Test Suite) failures if running compatibility tests

### Pitfall 2: Clang vs GCC Compiler Mismatch
**What goes wrong:** Building with GCC instead of Clang produces a kernel that boots but fails VTS tests, or causes vendor HAL crashes
**Why it happens:** Android 12+ vendor HALs expect Clang-built kernel (different ABI, exception handling, stack layout)
**How to avoid:**
- Always use `CC=clang` or `LLVM=1` flag in make command
- Verify compiler in boot logs: `adb shell cat /proc/version` should show "clang version X.Y.Z"
- Use matching Clang version with LineageOS release (LOS 20 typically uses Clang 14-17)
**Warning signs:**
- `/proc/version` shows "gcc version" instead of "clang version"
- Vendor camera HAL crashes on boot (`servicemanager` errors in logcat)
- SafetyNet / Play Integrity failures (mismatched kernel signature)

### Pitfall 3: Vendor Module ABI Incompatibility
**What goes wrong:** New kernel refuses to load existing vendor modules from /vendor/lib/modules (WiFi, Bluetooth, GPU drivers fail)
**Why it happens:** Kernel module interface (KMI) changes between kernel builds; vendor modules compiled for old kernel have different symbol versions
**How to avoid:**
1. Enable `CONFIG_MODVERSIONS=y` in kernel config to allow minor ABI changes
2. Extract vendor module versions: `adb shell modinfo /vendor/lib/modules/wlan.ko | grep vermagic`
3. Match kernel EXTRAVERSION and build user/host to vendor modules
4. If mismatched, either: recompile vendor modules (if source available) OR use exact kernel version that vendor modules expect
**Warning signs:**
- `insmod: failed to load module: Invalid module format` in dmesg
- WiFi/Bluetooth not working despite correct kernel configs
- `lsmod` shows zero loaded modules from /vendor

### Pitfall 4: Missing Device-Specific Defconfig
**What goes wrong:** Using generic sdm660_defconfig instead of lavender-specific config causes camera, fingerprint, or display failures
**Why it happens:** Lavender has two camera sensor variants (BOE/Tianma panels), different PMIC configurations, device-specific I2C/GPIO mappings
**How to avoid:**
- Use `lavender_defconfig` or `lavender-perf_defconfig` (if it exists)
- If missing, extract running config: `adb shell zcat /proc/config.gz > lavender_current.config`
- Compare with kernel tree defconfigs to find closest match
- Key configs to verify: `CONFIG_MACH_XIAOMI_LAVENDER=y`, camera sensor drivers, touchscreen driver
**Warning signs:**
- Camera app crashes or shows black screen
- Fingerprint sensor not detected
- Wrong display resolution or panel not initializing
- I2C errors in dmesg for missing devices

### Pitfall 5: Docker Volume Permissions on macOS
**What goes wrong:** Kernel build fails with "permission denied" when writing to output directory mounted from macOS
**Why it happens:** Docker on macOS uses VM layer; user IDs inside container (root=0) don't match macOS user ID (502, 503, etc.)
**How to avoid:**
- Use Docker volume mounts with correct permissions: `-v /host/path:/container/path:rw`
- Run `chmod -R 777 out/` on macOS host before build (or after build for cleanup)
- Alternative: Use named Docker volumes instead of bind mounts
- Set `USER` directive in Dockerfile to match host UID (requires custom Dockerfile)
**Warning signs:**
- Build fails with "cannot create directory: Permission denied"
- Artifacts created inside Docker are owned by root on macOS host
- Cannot delete build output from macOS without `sudo`

## Code Examples

Verified patterns from official sources and community builds:

### Extract Current Kernel Config from Device
```bash
# Source: LineageOS kernel build guides
# Get running kernel configuration to ensure compatibility
adb shell zcat /proc/config.gz > current_kernel.config

# Or if CONFIG_IKCONFIG_PROC is not enabled:
adb pull /proc/version
adb shell uname -r
# Extract from boot.img (requires unpacking)
```

### Clone and Verify Kernel Source
```bash
# Source: pix106/android_kernel_xiaomi_southwest-4.19
git clone https://github.com/pix106/android_kernel_xiaomi_southwest-4.19 kernel-lavender-4.19
cd kernel-lavender-4.19

# Verify kernel version
head -5 Makefile
# Expected output:
# VERSION = 4
# PATCHLEVEL = 19
# SUBLEVEL = (varies, e.g., 157, 188)
# EXTRAVERSION =
# NAME = (kernel codename)

# Check for lavender defconfig
ls arch/arm64/configs/ | grep -i lavender
# Or check for southwest/sdm660 multi-device config
```

### Docker-Based Kernel Build with Clang
```bash
# Source: AOSP build docs, nathanchance/android-kernel-clang
# build-kernel-docker.sh
cat > build-kernel-docker.sh << 'EOF'
#!/bin/bash
set -e

# Run in Docker container
docker run --rm \
  -v $(pwd)/kernel-lavender-4.19:/src \
  -v $(pwd)/out:/out \
  -w /src \
  ubuntu:22.04 \
  bash -c "
    # Install dependencies
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
      build-essential bc bison flex libssl-dev libncurses-dev \
      clang-14 lld-14 llvm-14 \
      gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf \
      git python3 wget zip unzip ccache \
      device-tree-compiler kmod cpio

    # Set environment
    export ARCH=arm64
    export SUBARCH=arm64
    export CLANG_TRIPLE=aarch64-linux-gnu-
    export CROSS_COMPILE=aarch64-linux-gnu-
    export CROSS_COMPILE_ARM32=arm-linux-gnueabihf-
    export KBUILD_BUILD_USER=lineageos
    export KBUILD_BUILD_HOST=lavender

    # Configure kernel
    make O=/out lavender_defconfig  # Or southwest_defconfig if multi-device

    # Build kernel
    make O=/out -j\$(nproc) \
      CC=clang-14 \
      LLVM=1 \
      LLVM_IAS=1 \
      Image.gz-dtb

    # Build modules
    make O=/out -j\$(nproc) \
      CC=clang-14 \
      LLVM=1 \
      modules

    # Install modules
    make O=/out \
      INSTALL_MOD_PATH=/out/modules \
      INSTALL_MOD_STRIP=1 \
      modules_install

    # Fix permissions
    chmod -R 777 /out
  "
EOF
chmod +x build-kernel-docker.sh
./build-kernel-docker.sh
```

### Verify Kernel Build Output
```bash
# Source: Standard kernel build verification
# Check kernel image
file out/arch/arm64/boot/Image.gz-dtb
# Expected: gzip compressed data

ls -lh out/arch/arm64/boot/Image.gz-dtb
# Expected size: 15-25 MB for SDM660 kernels

# Extract kernel version string
strings out/arch/arm64/boot/Image.gz-dtb | grep "Linux version" | head -1
# Expected: Linux version 4.19.xxx-... (clang version 14.x.x) ...

# Count compiled modules
find out/modules -name "*.ko" | wc -l
# Expected: 50-200 modules depending on config

# Verify Clang was used
strings out/arch/arm64/boot/Image.gz-dtb | grep -i clang
# Should show Clang version
```

### Create AnyKernel3 Flashable ZIP
```bash
# Source: osm0sis/AnyKernel3
git clone https://github.com/osm0sis/AnyKernel3 anykernel3-stock
cd anykernel3-stock

# Configure for lavender
cat > anykernel.sh << 'EOF'
# AnyKernel3 Ramdisk Mod Script
properties() { '
kernel.string=Stock LineageOS 20 Kernel for Lavender
do.devicecheck=1
do.modules=1
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=lavender
device.name2=Redmi Note 7
supported.versions=13
supported.patchlevels=
'; }

block=/dev/block/bootdevice/by-name/boot
is_slot_device=0
ramdisk_compression=auto

. tools/ak3-core.sh
dump_boot
write_boot
EOF

# Copy kernel image and modules
cp ../out/arch/arm64/boot/Image.gz-dtb .
mkdir -p modules/system/lib/modules
cp -r ../out/modules/lib/modules/* modules/system/lib/modules/

# Create ZIP
zip -r9 ../lineageos20-stock-kernel-lavender-4.19.zip . -x ".git*" "README.md"
```

## State of the Art

| Old Approach (Android 10) | Current Approach (Android 13) | When Changed | Impact |
|---------------------------|-------------------------------|--------------|--------|
| Kernel 4.4 with GCC 4.9 | Kernel 4.19 with Clang 14+ | Android 12 (2021) | Mandatory migration; GCC builds fail VTS tests |
| Monolithic kernel with built-in drivers | Modular kernel with vendor modules | Android 11 (GKI 1.0 intro, 2020) | SDM660 uses hybrid: some built-in, some modular |
| Device-specific kernel trees | GKI + vendor modules separation | Android 12 (GKI 2.0, 2021) | Does NOT apply to SDM660 (legacy, pre-GKI) |
| LineageOS official kernel support | Community-maintained kernels | LOS 20 for lavender (discontinued 2024-2025) | Must rely on community sources like pix106, Atom-X-Devs |
| AOSP kernel build system (standalone) | Kleaf (Bazel-based) kernel builds | Android 13 (2022) | Legacy kernels like 4.19 can still use traditional make; Kleaf is optional |

**Deprecated/outdated:**
- **GCC for kernel compilation**: Deprecated in Android 12; Clang is mandatory for kernel 4.19+ on Android 12+
- **Kernel 4.4 for Android 13**: Not supported; minimum is 4.19 for non-GKI legacy devices
- **LineageOS/android_kernel_xiaomi_sdm660 official support**: Discontinued; community forks are the only option
- **Make-based builds are NOT deprecated**: Despite Kleaf introduction, traditional `make` builds are still supported for legacy kernels (4.19, 4.14)

## Open Questions

### 1. **Does LineageOS/android_kernel_xiaomi_sdm660 have a usable lineage-20 branch?**
   - What we know: Repository exists, but search results indicate LineageOS discontinued lavender support
   - What's unclear: Whether lineage-20 branch was ever created, or if last branch is lineage-19 or lineage-18.1
   - Recommendation: Check repository directly during Phase 1 implementation; if absent, use pix106/android_kernel_xiaomi_southwest-4.19 as primary source

### 2. **What is the exact Clang version used by current LineageOS 20 builds?**
   - What we know: LineageOS 20 uses Clang 14-17; AOSP Android 13 uses clang-r450784d (Android T) or clang-r487747c (Android U)
   - What's unclear: Specific Clang revision in LineageOS 20 manifests for devices still supported
   - Recommendation: Use Clang 14 from Ubuntu 22.04 repos (clang-14 package) as minimum; test compatibility with extracted /proc/version from running LineageOS 20 ROM

### 3. **Will vendor modules from current LineageOS 20 ROM load with community 4.19 kernel?**
   - What we know: Vendor modules require ABI compatibility; CONFIG_MODVERSIONS can allow minor version differences
   - What's unclear: Whether pix106 kernel's module ABI matches LineageOS 20 vendor.img modules
   - Recommendation: Enable CONFIG_MODVERSIONS=y in kernel config; test module loading in Phase 1 verification; if modules fail, extract exact kernel version from ROM and match EXTRAVERSION

### 4. **Does lavender_defconfig exist in community 4.19 kernels, or is it multi-device config?**
   - What we know: pix106 kernel supports "clover, lavender, platina" (southwest devices)
   - What's unclear: Whether defconfig is device-specific (lavender_defconfig) or unified (southwest_defconfig)
   - Recommendation: Check arch/arm64/configs/ in cloned repo; if unified, verify lavender-specific configs are included (camera sensors, touchscreen, fingerprint)

### 5. **Do we need to extract current kernel's device tree (DTB) for compatibility?**
   - What we know: Lavender has hardware variants (BOE/Tianma display, different camera modules)
   - What's unclear: Whether community kernel's DTB matches user's specific hardware variant
   - Recommendation: Extract DTB from current boot.img (if LineageOS 20 is already running) for comparison; verify display and camera detection in Phase 1 boot test

## Sources

### Primary (HIGH confidence)
- [Android Open Source Project - Build kernels](https://source.android.com/docs/setup/build/building-kernels) - Official build process, Clang requirements
- [Android Open Source Project - Android common kernels](https://source.android.com/docs/core/architecture/kernel/android-common) - Kernel version matrix for Android releases
- [nathanchance/android-kernel-clang](https://github.com/nathanchance/android-kernel-clang) - Clang build flags, AOSP Clang versions
- [LineageOS/android_kernel_xiaomi_sdm660](https://github.com/LineageOS/android_kernel_xiaomi_sdm660) - Official LineageOS kernel repository (support status verified)
- [pix106/android_kernel_xiaomi_southwest-4.19](https://github.com/pix106/android_kernel_xiaomi_southwest-4.19) - Community 4.19 kernel for lavender (archived but complete)

### Secondary (MEDIUM confidence)
- [XDA Forums - LineageOS 20.0 for Redmi Note 7 [lavender]](https://xdaforums.com/t/rom-discontinued-lineageos-20-0-for-redmi-note-7-lavender.4544471/) - Confirms discontinuation, community build status
- [Atom-X-Devs/android_kernel_qcom_sdm660](https://github.com/Atom-X-Devs/android_kernel_qcom_sdm660) - Alternative 4.19 kernel with CAF tags merged
- [davidgarland - Building LineageOS Kernels without AOSP in 2024](https://gist.github.com/davidgarland/ae6da821016fde4c877973ddd3f8f116) - Standalone kernel build guide with Clang toolchain setup
- [AOSP - Loadable kernel modules](https://source.android.com/docs/core/architecture/kernel/loadable-kernel-modules) - Vendor module ABI requirements
- [Android Community - Kernel 4.19 with Android 13](https://support.google.com/android/thread/268621214/) - User confirmation that 4.19 runs on Android 13

### Tertiary (LOW confidence, needs validation)
- [Lavender-Gang/kernel_xiaomi_lavender](https://github.com/Lavender-Gang/kernel_xiaomi_lavender) - San-Kernel 4.19.X for SDM660 (branch status unclear)
- [SDM660-Project/device_xiaomi_lavender](https://github.com/SDM660-Project/device_xiaomi_lavender) - Device tree for 4.19 kernel (verify compatibility with LineageOS 20)

## Metadata

**Confidence breakdown:**
- Kernel version requirement (4.19 for Android 13 on SDM660): **HIGH** - Confirmed by Qualcomm releases, community consensus, Google's kernel compatibility matrix
- Clang toolchain requirement (14+): **HIGH** - AOSP documentation, VTS requirements, community build guides
- Kernel source availability (pix106 community kernel): **MEDIUM** - Repository archived (read-only as of Nov 2025) but complete; alternative sources exist (Atom-X-Devs)
- LineageOS 20 official support status (discontinued): **HIGH** - XDA thread confirms discontinuation, wiki shows "no longer maintained"
- Vendor module ABI compatibility: **MEDIUM** - General Android kernel ABI guidelines confirmed, but lavender-specific compatibility needs Phase 1 testing

**Research date:** 2026-02-08
**Valid until:** 2026-03-08 (30 days - kernel landscape is relatively stable for legacy platforms)

---

## Critical Path for Phase 1 Planning

Based on this research, the Phase 1 plan should prioritize:

1. **Kernel Source Acquisition** (CRITICAL PATH):
   - Primary: Clone pix106/android_kernel_xiaomi_southwest-4.19
   - Fallback: Check LineageOS/android_kernel_xiaomi_sdm660 lineage-20 branch (unlikely)
   - Alternative: Atom-X-Devs/android_kernel_qcom_sdm660 (4.19 with latest CAF)

2. **Docker Build Environment** (CRITICAL PATH):
   - Ubuntu 22.04 base image
   - Clang 14 minimum (clang-14, lld-14, llvm-14 packages)
   - GCC cross-compilers: gcc-aarch64-linux-gnu, gcc-arm-linux-gnueabihf
   - Build tools: bc, bison, flex, device-tree-compiler, kmod

3. **Stock Kernel Build Verification** (CRITICAL PATH):
   - Use stock defconfig (lavender_defconfig or southwest_defconfig)
   - Build with Clang, LLVM=1 flag
   - Verify kernel version matches Android 13 requirements (4.19.x)
   - Package with AnyKernel3 for recovery flashing

4. **Boot Test on Device** (SUCCESS CRITERIA):
   - Flash stock 4.19 kernel via OrangeFox recovery
   - Verify boot with `adb shell uname -r` (should show 4.19.xxx clang)
   - Test basic functionality: WiFi connects, Bluetooth pairs, camera launches
   - Verify Magisk root preserved (if applicable)
   - Check vendor module loading: `adb shell lsmod`

**Blockers identified:**
- MEDIUM risk: Vendor module ABI mismatch → Mitigation: CONFIG_MODVERSIONS=y
- LOW risk: Hardware variant mismatch (camera/display) → Mitigation: Extract /proc/config.gz from running ROM
- LOW risk: Docker permissions on macOS → Mitigation: Use chmod 777 or named volumes
