# ARCHITECTURE.md — NetHunter Android 13 Port Architecture

## Executive Summary

A complete Kali NetHunter port for Android 13 consists of four major components that integrate through the custom kernel as the foundation layer. Porting from Android 10 to Android 13 introduces significant changes in the boot chain, partition layout, and system integration.

---

## 1. Component Overview

### Custom Kernel (Foundation Layer)
- **Purpose**: Modified Linux kernel enabling all NetHunter attack capabilities
- **Location**: Compiled from kernel source, flashed to boot partition
- **Key features**: WiFi monitor mode, packet injection, HID gadget, Bluetooth attack support
- **Android 13 requirement**: Kernel 4.14+ (4.19 recommended) vs 4.4 on Android 10
- **Key configs**: MAC80211, CFG80211_WEXT, USB_CONFIGFS_F_HID, BT_BNEP, BT_HIDP
- **Interfaces**: nl80211 (WiFi), configfs (USB gadget), HCI (Bluetooth), character devices

### NetHunter Android App (Orchestration Layer)
- **Purpose**: User interface for managing attacks and chroot
- **Location**: Installed as APK via NetHunter installer
- **Key features**: Attack management, chroot mounting, terminal emulator, tool launcher
- **Requirements**: Root access (Magisk), Android 13 scoped storage compatibility
- **Interfaces**: Shell commands to chroot, kernel sysfs/configfs, Magisk su

### Kalifs Chroot (Tooling Layer)
- **Purpose**: Full Kali Linux ARM64 filesystem with 2000+ penetration testing tools
- **Location**: `/data/local/nhsystem/kalifs/`
- **Key features**: aircrack-ng, Metasploit, Burp Suite, Bluetooth tools, WiFi tools
- **Requirements**: ~4-10GB storage, root access for mount operations
- **Interfaces**: Bind mounts to `/sdcard`, network namespace sharing, device node access

### NetHunter Installer (Packaging Layer)
- **Purpose**: Recovery-flashable ZIP combining all components
- **Location**: Flashed via OrangeFox/TWRP recovery
- **Key features**: Boot partition modification, app installation, ramdisk patching
- **Requirements**: Custom recovery, unlocked bootloader
- **Interfaces**: Edify/shell updater-script, boot image manipulation

---

## 2. Critical Android 13 Changes

### Boot Chain
- **Boot image format v4** (vs v2 on Android 10)
- **Vendor boot partition separation**: boot + vendor_boot on some devices
- **AVB2.0 verification**: vbmeta must be disabled or patched for custom kernel
- **Note**: Lavender uses non-A/B partitioning — simpler than A/B devices

### Kernel Requirements
- Minimum version 4.14 (4.19 recommended for better driver support)
- New required Android 13 configs: `ANDROID_BINDERFS`, `PSI`, `MEMCG`, `BPF_SYSCALL`
- Must preserve all NetHunter configs from 4.4 kernel
- Clang 14+ toolchain (mandatory for Android 12+)

### System Integration Changes
- Init script syntax updates for Android 13
- Magisk 25+ required for Android 13 policy injection
- SELinux enforcing mode (stricter than Android 10)
- Scoped storage impact on file access from chroot

---

## 3. Data Flow

### WiFi Attack Flow
```
User (NetHunter App)
  → Shell command to chroot
    → /kali/usr/bin/airmon-ng
      → Kernel nl80211 subsystem
        → cfg80211/mac80211 stack
          → WiFi Driver Module (e.g., rtl8188eus.ko)
            → USB OTG → External WiFi Adapter
```

### HID Attack Flow
```
User (NetHunter App)
  → /config/usb_gadget/g1/functions/hid.usb0
    → Kernel USB configfs
      → USB gadget driver
        → USB OTG port → Target computer sees keyboard/mouse
```

### Bluetooth Attack Flow
```
User (NetHunter App)
  → Shell command to chroot
    → /kali/usr/bin/hcitool / bluetoothctl
      → Kernel HCI subsystem
        → BT_BNEP / BT_HIDP / BT_RFCOMM modules
          → Internal Bluetooth hardware (QCA6174)
```

### Boot Chain
```
Bootloader
  → Load boot.img (custom NetHunter kernel)
    → Verify vbmeta (disabled/patched)
      → Execute kernel
        → Init first stage (mount partitions)
          → Init second stage (init.nethunter.rc)
            → Load kernel modules (WiFi, BT, HID)
              → Configure USB gadget defaults
                → Start Android framework
                  → NetHunter app ready
```

---

## 4. Build Order (Dependencies)

### Phase 1: Kernel Source & Build Environment
- Find and validate LOS 20 kernel source for lavender
- Set up Clang 14+ toolchain in Docker
- Verify stock kernel builds and boots
- **No dependencies** — foundation for everything else

### Phase 2: NetHunter Kernel Patches
- Apply NetHunter patches to new kernel source
- Port WiFi driver configs (cfg80211, mac80211)
- Enable HID gadget, Bluetooth modules
- Create `lavender-nethunter-a13_defconfig`
- **Depends on**: Phase 1 (working kernel source + build env)

### Phase 3: External WiFi Drivers
- Integrate RTL8188EUS driver (TL-WN722N v2/v3)
- Integrate ath9k_htc driver (TL-WN722N v1)
- Integrate RTL8812AU driver (5GHz adapters)
- Build as loadable modules (.ko)
- **Depends on**: Phase 2 (kernel with NetHunter patches compiles)

### Phase 4: AnyKernel3 Packaging
- Update AnyKernel3 for Android 13 boot format
- Configure for lavender device specifics
- Package kernel image + modules into flashable ZIP
- Test flash and boot cycle
- **Depends on**: Phase 2 + 3 (compiled kernel + modules)

### Phase 5: Full NetHunter Integration
- NetHunter app compatibility verification
- Kalifs chroot setup and testing
- Init script creation (init.nethunter.rc)
- SELinux policy handling via Magisk
- Complete installer ZIP packaging
- **Depends on**: Phase 4 (bootable custom kernel)

---

## 5. AnyKernel3 vs Full NetHunter Installer

| Aspect | AnyKernel3 (Kernel-Only) | Full NetHunter Installer |
|--------|--------------------------|--------------------------|
| Size | 50-100 MB | 500MB - 10GB (with kalifs) |
| Contents | Kernel + modules + ramdisk patches | Kernel + app + kalifs + tools |
| Use case | Development iteration, kernel updates | Complete installation from scratch |
| Build complexity | Low | High |
| Advantage | Fast testing cycles | Single-package distribution |

**Strategy**: Build AnyKernel3 first (fast iteration), then create full installer once kernel is validated.

---

## 6. Key File Locations

| Component | Current Location | Purpose |
|-----------|-----------------|---------|
| Kernel source (A10) | `Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/` | Reference only for A13 port |
| Build scripts | `build_kernel_phase4.sh`, `build_kernel_phase4_macos.sh` | Adapt for new kernel + Clang |
| AnyKernel3 template | `anykernel3-template/` | Update for Android 13 |
| Reference kernel | `Kernel/Kern_02-24-kernel-nethunter-20201113-lavender-oldcam-ten/` | Module structure reference |
| NetHunter patches | `kali_dev/kali-nethunter-kernel/patches/` | Need 4.14/4.19 compatible versions |
| NetHunter installer | `nethunter-2024.1-*.zip` | Reference for installer structure |

---

## 7. Integration Points & Risks

| Integration Point | Risk Level | Mitigation |
|-------------------|-----------|------------|
| Kernel ↔ Android 13 boot chain | HIGH | Verify boot format, test with stock first |
| NetHunter patches ↔ 4.14/4.19 kernel | HIGH | Incremental patch application, manual rebase |
| WiFi drivers ↔ new kernel | MEDIUM | Use aircrack-ng maintained driver repos |
| Magisk ↔ custom kernel | LOW | Well-documented integration path |
| NetHunter app ↔ Android 13 | LOW | App is actively maintained for Android 13 |
| Chroot ↔ SELinux | MEDIUM | Magisk permissive policies for specific domains |

---
*Architecture research: 2026-02-08*
