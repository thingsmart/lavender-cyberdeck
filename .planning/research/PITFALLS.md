# PITFALLS.md — NetHunter Android 13 Porting Pitfalls

## Executive Summary

9 critical and high-priority pitfalls identified for porting NetHunter to Android 13 on SDM660 (Redmi Note 7). Most failures stem from 3 root causes: using the wrong kernel base, ignoring SELinux, and assuming Android 10 paths/APIs still work on Android 13.

---

## Critical Pitfalls

### 1. Kernel Version Mismatch (GKI vs Legacy)
**Severity**: CRITICAL
**Phase**: Phase 1 (Kernel Source)

**The pitfall**: Most projects fail by trying to use kernel 4.4 (Android 10) on Android 13, or upgrading to mainline 5.x+. Android 13 on SDM660 expects kernel 4.14+ but NOT GKI 2.0 (which requires 5.4+).

**Warning signs**:
- Boot loops with no clear error messages
- Kernel panic during init (Binder/Ashmem incompatibility)
- `androidboot.hardware` not matching expected values
- Vendor modules refuse to load

**Prevention**:
- Use the **exact kernel source** that LineageOS 20 uses for lavender
- Do NOT try to upgrade the old 4.4.234 kernel to work with Android 13
- Do NOT use mainline Linux — missing Qualcomm proprietary drivers
- Verify with: `adb shell cat /proc/version` matches ROM expectations

**From this project**: The existing `android_kernel_xiaomi_lavender-Nethunter-v3.5` (4.4.234) is Android 10 only. Must find the LOS 20 kernel source.

---

### 2. SELinux Policy Incompatibility
**Severity**: CRITICAL
**Phase**: Phase 2 (Kernel Patches) + Phase 5 (Integration)

**The pitfall**: Projects disable SELinux entirely (`setenforce 0`) to "make things work" instead of fixing policies. This creates a false sense of progress — everything works in permissive but breaks in enforcing. Android 13 has stricter policies than Android 10.

**Warning signs**:
- Everything works in permissive mode, fails in enforcing
- `dmesg | grep avc` shows hundreds of denials
- NetHunter app can't access kernel interfaces
- Chroot fails to mount

**Prevention**:
- Stay in **enforcing mode from day one** during development
- Use Magisk's `sepolicy` injection for targeted exceptions
- Fix denials one by one with `audit2allow` to generate policies
- Never ship a permissive kernel — it's a security risk even for a lab device
- Test each attack vector in enforcing mode before moving on

**Key denials to expect on Android 13**:
- Monitor mode interface creation (nl80211)
- USB gadget configfs writes
- Chroot mount operations
- Raw packet socket creation

---

### 3. USB Gadget ConfigFS Structure Changes
**Severity**: CRITICAL
**Phase**: Phase 2 (HID Attacks)

**The pitfall**: USB gadget paths and initialization changed between Android 10 and 13. HID attacks fail silently because hardcoded paths don't exist or the init sequence is different.

**Warning signs**:
- `/config/usb_gadget/g1/` directory missing after boot
- HID function directory doesn't appear even with kernel support
- NetHunter app reports "HID interface not found"
- USB connection to target computer shows nothing

**Prevention**:
- Map the **actual ConfigFS structure** on stock LOS 20 first: `find /config/usb_gadget/ -type f`
- Compare with Android 10 structure to identify changes
- Update NetHunter init scripts to match Android 13 paths
- Verify USB gadget init sequence in `init.usb.rc` and `init.usb.configfs.rc`
- Test HID function creation manually before relying on NetHunter app

**From this project**: Previous HID attack failures likely caused by ConfigFS path mismatches.

---

## High Priority Pitfalls

### 4. WiFi Driver Monitor Mode Regression
**Severity**: HIGH
**Phase**: Phase 3 (WiFi Drivers)

**The pitfall**: Drivers that worked on kernel 4.4 break on 4.14+ due to wireless subsystem API changes (cfg80211/mac80211 evolution). Driver compiles but monitor mode doesn't actually work.

**Warning signs**:
- Driver loads successfully (`lsmod` shows it)
- `iw list` shows "monitor mode: no" or doesn't list monitor
- `airmon-ng start wlan1` creates interface but no packets captured
- Kernel log shows `cfg80211` or `nl80211` errors

**Prevention**:
- Use **aircrack-ng maintained driver repos** (not old forks):
  - RTL8188EUS: `github.com/aircrack-ng/rtl8188eus`
  - RTL8812AU: `github.com/aircrack-ng/rtl8812au`
- These repos actively maintain monitor mode patches for newer kernels
- Test each adapter **individually** — don't batch test
- Verify with: `iw phy phyN info | grep monitor` before attempting injection
- Test injection with: `aireplay-ng -9 wlan1mon`

**From this project**: Internal ATH10K has known remoteproc crash — always test with external USB adapter.

---

### 5. Bluetooth Attack Stack Incomplete
**Severity**: HIGH
**Phase**: Phase 2 (Bluetooth)

**The pitfall**: Android 13 uses a different Bluetooth HAL (AIDL instead of HIDL). Kernel BT support may work for normal pairing but NetHunter attack tools need lower-level access that the new HAL blocks.

**Warning signs**:
- `hcitool scan` works but `l2ping` fails with protocol errors
- BT pairing works but BadBT keyboard emulation doesn't
- `hciconfig hci0 down` fails (HAL holds the device)
- RFCOMM connections rejected

**Prevention**:
- Enable ALL BT kernel configs: `BT_BNEP=y`, `BT_HIDP=y`, `BT_RFCOMM=y`, `BT_RFCOMM_TTY=y`
- Validate full BT stack on stock LOS 20 kernel **before** applying NetHunter patches
- Test `hciconfig`, `hcitool`, `l2ping`, `rfcomm`, `sdptool` individually
- May need to stop Android BT service before using tools: `svc bluetooth disable`

**From this project**: `CONFIG_BT_BNEP` and `CONFIG_BT_HIDP` were **disabled** in the Android 10 defconfig. This directly caused the "BT paired but no attacks" failure the user experienced.

---

### 6. Vendor Module ABI Compatibility
**Severity**: HIGH
**Phase**: Phase 1 (Kernel Build)

**The pitfall**: Camera, WiFi firmware, GPU, and other vendor modules won't load if the kernel version string doesn't match exactly what the vendor binaries expect. Even a minor version difference can cause `insmod` failures.

**Warning signs**:
- Camera app crashes immediately
- WiFi firmware fails to load (`dmesg | grep firmware`)
- GPU rendering broken (blank screen or artifacts)
- Module loading fails with "version magic mismatch"

**Prevention**:
- Extract the **exact kernel version string** from the stock LOS 20 boot.img
- Set `CONFIG_LOCALVERSION` to match exactly
- Use `LOCALVERSION_AUTO=n` to prevent git hash appending
- Verify with: `modinfo <module>.ko | grep vermagic` vs `uname -r`
- If building from LOS 20 kernel source, keep their version string

**From this project**: Current config uses `-Team420-Nethunter-V3.2` suffix — must update for Android 13 kernel.

---

## Medium Priority Pitfalls

### 7. AnyKernel3 Device Detection Mismatch
**Severity**: MEDIUM
**Phase**: Phase 4 (Packaging)

**The pitfall**: Using the wrong AnyKernel3 template flashes the kernel to the wrong partition or fails device detection in recovery.

**Warning signs**:
- Recovery shows "This package is for [wrong device]"
- Flash succeeds but device doesn't boot (wrong partition)
- Modules installed to wrong paths

**Prevention**:
- Update ALL device identifiers in `anykernel.sh`:
  ```
  device.name1=lavender
  device.name2=Redmi Note 7
  supported.versions=13
  block=boot
  is_slot_device=0
  ```
- Verify partition path: `/dev/block/bootdevice/by-name/boot`
- Check if Android 13 changed the boot image format (v4 vs v2)
- Test flash in recovery before rebooting

**From this project**: AnyKernel3 template is configured for OnePlus 7 Pro — build scripts override this, but must verify for Android 13.

---

### 8. NetHunter Patch Conflicts on Newer Kernels
**Severity**: MEDIUM
**Phase**: Phase 2 (Kernel Patches)

**The pitfall**: Patches written for kernel 4.4 don't apply cleanly to 4.14/4.19. The build succeeds but patches create subtle bugs — functions called with wrong signatures, missing error handling, or silently skipped features.

**Warning signs**:
- `git am` shows "Hunk succeeded with offset" warnings
- Patch applies but kernel crashes at runtime in patched code
- Feature seems to work but fails under specific conditions
- `dmesg` shows warnings from patched subsystems

**Prevention**:
- Apply patches **incrementally** — one patch at a time, build and test
- For each failed patch: manually review the diff, understand what changed in 4.14+
- Check if NetHunter already has patches for newer kernels: `kali-nethunter-kernel/patches/4.14/` or `4.19/`
- Focus on the critical patches first: WiFi injection, HID gadget, BT support
- Keep a log of which patches applied cleanly vs needed manual resolution

---

### 9. Build Environment Toolchain Skew
**Severity**: MEDIUM
**Phase**: Phase 1 (Build Environment)

**The pitfall**: Using different compiler versions between builds creates non-deterministic bugs and module ABI mismatches. GCC vs Clang differences cause subtle issues.

**Warning signs**:
- Module `vermagic` doesn't match running kernel
- Modules from separate build fail to load
- Build succeeds on Docker but fails on macOS (or vice versa)
- Random crashes in modules built with different flags

**Prevention**:
- Pin **exact toolchain version** in Docker and build scripts
- Android 13 kernels should use Clang 14+ (not GCC)
- Use the same Docker image for ALL builds — never mix toolchains
- Set `CROSS_COMPILE`, `CC`, `CLANG_TRIPLE` consistently
- Verify with: `cat /proc/version` shows expected compiler string

**From this project**: Current setup uses GCC (`aarch64-linux-gnu-gcc`) — must switch to Clang for Android 13.

---

## Prevention Strategy by Phase

### Phase 1: Kernel Source & Build Environment
- [ ] Find exact LOS 20 kernel source for lavender (Pitfall #1)
- [ ] Extract stock kernel version string from boot.img (Pitfall #6)
- [ ] Set up Clang 14+ toolchain in Docker (Pitfall #9)
- [ ] Build and boot stock kernel first — verify basic functionality (Pitfall #1)

### Phase 2: NetHunter Kernel Patches
- [ ] Apply patches incrementally, not all at once (Pitfall #8)
- [ ] Enable BT_BNEP and BT_HIDP from day one (Pitfall #5)
- [ ] Map USB gadget ConfigFS structure on stock ROM (Pitfall #3)
- [ ] Test in SELinux enforcing mode (Pitfall #2)

### Phase 3: WiFi Drivers
- [ ] Use aircrack-ng maintained driver repos (Pitfall #4)
- [ ] Test each adapter individually (Pitfall #4)
- [ ] Verify monitor mode AND injection, not just driver loading (Pitfall #4)

### Phase 4: Packaging
- [ ] Update AnyKernel3 for lavender + Android 13 (Pitfall #7)
- [ ] Verify boot image format compatibility (Pitfall #7)

### Phase 5: Integration
- [ ] Test all attack vectors in SELinux enforcing (Pitfall #2)
- [ ] Validate Magisk survives kernel flash (Pitfall #2)
- [ ] Test full NetHunter app + chroot integration (Pitfall #3, #5)

---
*Pitfalls research: 2026-02-08*
