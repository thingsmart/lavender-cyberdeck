# STACK.md — Android 13 / LineageOS 20 NetHunter Kernel Stack Research

## Executive Summary

Porting NetHunter from Android 10 (kernel 4.4.234) to Android 13 (LineageOS 20) on the Redmi Note 7 requires:

1. **Kernel upgrade** from 4.4.234 to **4.14.x or 4.19.x LTS**
2. **Toolchain switch** from GCC to **Clang 14+ with LLVM** (Android standard since 2020)
3. **NetHunter patch adaptation** for newer kernel APIs
4. **Device tree updates** for Android 13 HAL requirements
5. **WiFi driver migration** to compatible versions

**Key Challenge**: LineageOS 20 official support for lavender is uncertain/discontinued as of 2025. Community builds exist but may use varying kernel versions.

**Overall Confidence**: MEDIUM (70%) - Stack is well-defined, but source availability and device-specific quirks are unknowns.

---

## 1. Kernel Source (Confidence: 60%)

### Recommended: LineageOS 20 Community Kernel

**Source locations to check**:
- `github.com/xiaomi-sdm660-devs/android_kernel_xiaomi_sdm660` (branch: `lineage-20.0` or `android-13`)
- `github.com/LineageOS/android_kernel_xiaomi_sdm660` (if official branch exists)

**Expected kernel version**: 4.14.x or 4.19.x LTS

**Why**: Pre-configured for lavender hardware (camera, fingerprint, WiFi firmware), device tree included, SELinux policies compatible with Android 13.

**Risk**: Active maintenance uncertain; camera variant support (BOE vs Tianma) needs verification.

### Fallback: CAF (Code Aurora Forum) Base

**Source**: `git.codelinaro.org` — SDM660 kernel (LA.UM.9.2.r1 or later, 4.14-based)

**Why**: Qualcomm's official SDM660 kernel, full control over modifications.

**Risk**: HIGH effort - requires extensive device-specific patches. Confidence: LOW (40%)

### What NOT to Use

- **Kernel 4.4.x** - EOL, incompatible with Android 13 Binder/Ashmem changes
- **Mainline Linux 5.x+** - Incomplete SDM660 support, missing Qualcomm drivers
- **Generic AOSP kernel** - Missing device-specific drivers

---

## 2. Toolchain (Confidence: 95%)

### Recommended: Clang 14+ (LLVM)

**Source**:
- AOSP prebuilt: `android.googlesource.com/platform/prebuilts/clang/host/linux-x86/clang-r450784d` (Clang 14.0.7)
- Google Android NDK r25+ (includes Clang 14.0+)

**Environment setup**:
```bash
export CLANG_TRIPLE=aarch64-linux-gnu-
export CROSS_COMPILE=aarch64-linux-android-
export CROSS_COMPILE_ARM32=arm-linux-androideabi-
export CC=clang
export CLANG_PATH=/path/to/clang-r450784d/bin
```

**Why**:
- Mandatory for Android 12+ kernels
- Better optimization (CFI, LTO) and smaller binaries
- Industry standard since 2020
- Superior Thumb-2 code generation for ARM64

**Alternative**: Clang 12/13 if source requires older version (some 4.14 kernels have compatibility issues with Clang 14+)

### What NOT to Use

- **GCC 4.9** - Incompatible with Android 13 kernel features
- **GCC 10+** - Not tested with Android kernels, ABI mismatches
- **Homebrew cross-compilers** - Missing Android-specific patches

---

## 3. NetHunter Kernel Patches (Confidence: 65%)

### Current Situation (Android 10)
- Patches from `github.com/offensive-security/kali-nethunter-kernel`
- Target: kernel 4.4.x
- Features: WiFi monitor mode, USB HID gadget, Bluetooth attacks, packet injection

### Expected Compatibility Issues with 4.14/4.19

1. **cfg80211/mac80211 API changes** - Function signatures evolved
2. **USB gadget configfs** - Path changes for Android 12+ (`/config/usb_gadget/g1/`)
3. **SELinux policies** - Stricter enforcement in Android 13
4. **VINTF manifest** - Hardware descriptor changes for WiFi HAL

### Adaptation Strategy

1. **Rebase patches** onto newer kernel:
   - Extract patches: `git format-patch` from 4.4 kernel
   - Apply to 4.14/4.19: `git am` or manual resolution
   - Focus on core: monitor mode, packet injection, HID gadget

2. **Driver updates**:
   - **RTL8188EUS, RTL8812AU**: Use updated versions from `aircrack-ng/rtl8812au` (supports 4.14+)
   - **ATH9K_HTC**: Backport from mainline if needed
   - **RT2800USB**: Should work with minor tweaks

3. **Incremental testing**: Apply patches one by one, rebuild, test

---

## 4. Build Environment (Confidence: 90%)

### Recommended: Docker on macOS

**Base image**: `ubuntu:22.04`

**Key components**:
```dockerfile
FROM ubuntu:22.04

RUN apt-get update && apt-get install -y \
    git bc bison flex libssl-dev make libc6-dev libncurses5-dev \
    python3 python3-pip zip curl wget \
    && rm -rf /var/lib/apt/lists/*

# Download AOSP Clang
RUN mkdir -p /opt/toolchains && \
    cd /opt/toolchains && \
    wget [AOSP Clang prebuilt URL] && \
    tar -xzf clang-r450784d.tar.gz

ENV PATH="/opt/toolchains/clang-r450784d/bin:${PATH}"
ENV CLANG_PATH="/opt/toolchains/clang-r450784d"
```

**Build script updates**:
- Modify `build_kernel_phase4.sh` to use Clang
- Update `CROSS_COMPILE` paths
- Add Clang flags: `-Wno-error=unused-command-line-argument`

---

## 5. AnyKernel3 Packaging (Confidence: 85%)

### Android 13 Requirements

1. **Boot image format v4** (header version 4)
2. **Ramdisk changes**: Vendor modules in `/vendor/lib/modules/`
3. **AnyKernel3 script updates**:
```bash
device.name1=lavender
supported.versions=13
block=boot
is_slot_device=0
do.modules=1
do.cleanup=1
```

---

## 6. Known Issues & Mitigations

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| LOS 20 source unavailable | HIGH | 40% | Use CAF base + backport device tree |
| NetHunter patch incompatibility | HIGH | 50% | Manual rebase, community help |
| Camera not working | MEDIUM | 60% | Build oldcam/newcam variants |
| SELinux blocks monitor mode | MEDIUM | 50% | Custom policies or Magisk |
| Internal WiFi crashes | LOW | 90% | Document limitation, use USB adapters |

---

## 7. Resources

### Official
- AOSP Kernel Build: `source.android.com/docs/core/architecture/kernel/building`
- AnyKernel3: `github.com/osm0sis/AnyKernel3`

### Community
- NetHunter kernel: `github.com/offensive-security/kali-nethunter-kernel`
- SDM660 devs: `github.com/xiaomi-sdm660-devs`
- XDA Redmi Note 7: `forum.xda-developers.com/c/xiaomi-redmi-note-7.8443/`

### Drivers
- RTL8188EUS: `github.com/aircrack-ng/rtl8188eus`
- RTL8812AU: `github.com/aircrack-ng/rtl8812au`

---

## Final Recommendation

**Proceed with Clang 14+ and LineageOS 20 community kernel (4.14 or 4.19 LTS).** Most practical path with acceptable risk.

**Critical first step**: Verify LineageOS 20 kernel source availability for lavender before committing to this stack.

**Overall confidence**: 70% - Feasible with effort, assuming source availability.

---
*Research date: 2026-02-08*
