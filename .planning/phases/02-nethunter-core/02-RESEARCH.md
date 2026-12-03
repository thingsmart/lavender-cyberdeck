# Phase 2: NetHunter Core - Research

**Researched:** 2026-04-19
**Domain:** Android kernel build + flash, Magisk module deployment, SELinux policy, NetHunter attack vector verification
**Confidence:** HIGH (most findings verified from repo artifacts and build logs)

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

- **D-01:** Use **magiskboot** to swap the kernel — NOT AnyKernel3 ZIP. AnyKernel3 aborts on this device (`ramdisk_size=0`, SAR layout).
- **D-02:** Create a separate **`flash_nethunter.sh`** script that handles ADB + magiskboot unpack/repack. Keep `build_nethunter_4.19.sh` as the build script only (clean separation).
- **D-03:** **Remove AnyKernel3 ZIP output** from the build script. It cannot be flashed and causes confusion. Build script should output only `Image.gz-dtb` + modules.
- **D-04:** magiskboot path on device: `/data/adb/magisk/magiskboot`. Boot partition: `/dev/block/bootdevice/by-name/boot` (no A/B slots).
- **D-05:** Package `.ko` files in a **Magisk module** with a `service.sh` that `insmod`s them at boot. Survives reboots automatically.
- **D-06:** Module location on device: **`/vendor/lib/modules/`** via Magisk overlay.
- **D-07:** Load order matters — insmod in sequence: `cfg80211.ko` → `mac80211.ko` → `ath.ko` → `ath9k_common.ko` → `ath9k_htc.ko`.
- **D-08:** Deploy `htc_9271.fw` (and `htc_7010.fw`) to **`/vendor/firmware/`** via the same Magisk module.
- **D-09:** Source firmware from the Kali chroot — `linux-firmware` package. Extract from `/data/local/nhsystem/kali-arm64/usr/lib/firmware/ath9k_htc/` on device.
- **D-10:** Firmware must be present before `ath9k_htc.ko` is loaded.
- **D-11:** **Stay SELinux enforcing** — add Magisk `sepolicy.rule` exceptions for NetHunter operations.
- **D-12:** Do NOT use `androidboot.selinux=permissive` in kernel cmdline. Enforcing with targeted exceptions is the target state.
- **D-13:** Phase 2 ends when **all 3 attack vectors are verified**: WiFi USB monitor mode, HID keyboard emulation, Bluetooth hcitool scan.

### Claude's Discretion

- Exact Magisk module structure (META-INF, module.prop format) — standard Magisk module layout
- Whether cfg80211/mac80211 ship as separate `.ko` or if ath9k_htc bundles them — verify after build
- Specific SELinux domains to target (insmod domain, netd, etc.) — figure out from SELinux denial logs during testing
- Boot backup strategy in `flash_nethunter.sh` — include `dd` backup of current boot before swap

### Deferred Ideas (OUT OF SCOPE)

- RTL8188EUS driver for TL-WN722N v2/v3 → Phase 3
- 5GHz adapter support (RTL8812AU) → v2 requirements
- Full NetHunter AnyKernel3 packaging (NH-01, NH-02) → Phase 4
- ath9k regulatory domain override → Phase 3 if needed
- BadBT full keyboard injection test against real target → post-Phase 2 if BT scan works

</user_constraints>

---

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| WIFI-01 | User can put external USB WiFi adapter into monitor mode | Build fix + ath9k_htc module deploy via Magisk enables AR9271 monitor mode |
| WIFI-02 | User can inject packets via external USB adapter (aireplay-ng -9) | mac80211 + cfg80211_wext in new kernel enables injection via aircrack-ng suite |
| HID-01 | USB HID gadget functional — device emulates keyboard when connected via USB | CONFIG_USB_CONFIGFS_F_HID=y already in defconfig; needs configfs setup script |
| HID-02 | DuckyScript payloads execute via NetHunter HID interface | hid-keyboard binary present at /system/xbin/hid-keyboard; needs /dev/hidg0 active |
| BT-01 | CONFIG_BT_BNEP, CONFIG_BT_HIDP, CONFIG_BT_RFCOMM all enabled | All three are in nethunter.config fragment; must verify they survive olddefconfig |
| BT-02 | User can scan for Bluetooth devices using hcitool from chroot | BT_BNEP + BT_HIDP in kernel; hcitool/bluez in chroot already installed |
| BT-03 | BadBT keyboard emulation works against target device | Depends on BT-02 + HID-01; deferred full test per CONTEXT.md deferred items |
| SYS-01 | SELinux enforcing mode with Magisk 25+ policy exceptions for NetHunter operations | Magisk sepolicy.rule file in module root; applied via magiskpolicy --apply at boot |

</phase_requirements>

---

## Summary

Phase 2 covers five distinct sub-domains: (1) fixing and running the 4.19 kernel build, (2) flashing the new kernel via magiskboot, (3) deploying ath9k_htc modules and firmware via a Magisk module, (4) applying SELinux policy exceptions, and (5) verifying all three attack vectors. The critical blocker is that the current `build_nethunter_4.19.sh` produces a failed build — the kernel source (`SouthWest-v3.18.2`) has `CONFIG_LLVM_POLLY=y` in its defconfig which requires Clang, but the `make` invocations in the build script do not pass `CC=clang-14` on the command line (only in the shell environment, which is insufficient).

A second critical config bug is that `CONFIG_WLAN_VENDOR_ATH` is left at `# not set` in the merged config, which silently prevents `ATH9K_HTC` from being selectable at all. The nethunter.config fragment must add `CONFIG_WLAN_VENDOR_ATH=y` to enable the entire ATH driver tree. Both bugs must be fixed before the kernel can be built.

The magiskboot swap method is confirmed working for SAR devices. The Magisk module structure for .ko + firmware deployment is straightforward. SELinux policy management via Magisk's `sepolicy.rule` uses a limited subset of rules that must be verified against Magisk 30.7 syntax. HID verification requires a physical USB cable to a host machine — this cannot be verified via WiFi ADB.

**Primary recommendation:** Fix the two build blockers first (Clang CC passthrough + WLAN_VENDOR_ATH), then build once and proceed linearly: flash kernel, deploy Magisk module, test each vector.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Kernel build (Image.gz-dtb + modules) | Build host (macOS + Docker) | — | Compiled on host, transferred to device |
| Kernel flash (magiskboot swap) | Device (shell as root) | Build host (ADB transport) | magiskboot runs on-device; host pushes files |
| Module deployment (.ko insmod) | Magisk service.sh (device) | — | Runs at late-start-service as root |
| Firmware deployment (htc_9271.fw) | Magisk service.sh (device) | — | Must run before insmod |
| SELinux policy exceptions | Magisk module (sepolicy.rule) | — | Applied at post-fs-data by Magisk |
| WiFi monitor mode | Kernel + ath9k_htc driver | Kali chroot (airmon-ng) | Driver handles hardware; userspace controls mode |
| HID gadget | Kernel (USB configfs) | Kali chroot (hid-keyboard) | Gadget node /dev/hidg0 from kernel; payloads from chroot |
| Bluetooth attacks | Kernel (BT_BNEP/BT_HIDP) | Kali chroot (hcitool/bluez) | Kernel exposes HCI; bluez userspace in chroot |

---

## Standard Stack

### Core
| Tool/Library | Version | Purpose | Why Standard |
|-------------|---------|---------|--------------|
| Clang | 14 (Ubuntu 22.04 package) | ARM64 cross-compiler for 4.19 kernel | Required by SouthWest defconfig (CONFIG_CC_IS_CLANG=y, CONFIG_LLVM_POLLY=y) |
| aarch64-linux-gnu-gcc | 11.x (Ubuntu 22.04) | CROSS_COMPILE prefix (assembler/linker fallback) | Clang cross-compile uses gnu binutils for as/ld |
| lld-14 | 14 | LLVM linker (LD=ld.lld-14) | Paired with clang-14; faster than gold |
| magiskboot | Magisk 30.7 (on-device) | Boot image unpack/repack | Only safe method for SAR devices |
| ADB | 1.0.41 (host) | File transfer + remote shell | Standard Android debug bridge |
| Docker | 29.x (host) | Isolated build environment | Ubuntu 22.04 container for consistent toolchain |

### Supporting
| Tool | Version | Purpose | When to Use |
|------|---------|---------|-------------|
| merge_config.sh | In-tree | Apply config fragment over base defconfig | Used in Step 4 of build script |
| magiskpolicy | Magisk 30.7 | Apply sepolicy.rule at boot | Magisk module infrastructure handles this automatically |
| busybox_nh | NetHunter built-in | insmod with proper context | Alternative to standard insmod if SELinux blocks |

### Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| ADB | flash_nethunter.sh, verification | Yes | 1.0.41 | — |
| Docker | build_nethunter_4.19.sh | Yes | 29.3.1 | — |
| Device (ADB connected) | flash + verify steps | NOT CONNECTED at research time | — | Connect before execution |

**Missing dependencies with no fallback:**
- Device must be connected via ADB (WiFi at 192.168.1.50:5555 or USB) before any flash/verify tasks

---

## Architecture Patterns

### System Architecture Diagram

```
[macOS Build Host]
     |
     | docker run -v project:/work ubuntu:22.04
     v
[Docker Container]
  build_nethunter_4.19.sh
  - lavender_defconfig
  - merge nethunter.config fragment
  - make CC=clang-14 Image.gz-dtb    <-- FIXED: CC on make cmdline
  - make modules
     |
     | output: Image.gz-dtb, ath9k_htc.ko (+ deps)
     v
[flash_nethunter.sh]
  adb push Image.gz-dtb /data/local/tmp/
  adb shell su -c "magiskboot unpack /dev/block/.../boot boot_backup.img"
  adb shell su -c "cp Image.gz-dtb kernel"
  adb shell su -c "magiskboot repack boot_backup.img new-boot.img"
  adb shell su -c "dd if=new-boot.img of=/dev/block/.../boot"
  adb reboot
     |
     | device reboots with new 4.19 kernel
     v
[Magisk post-fs-data]
  sepolicy.rule applied via magiskpolicy --apply
     |
     v
[Magisk late-start-service]
  service.sh:
  1. cp htc_9271.fw /vendor/firmware/ath9k_htc/
  2. insmod cfg80211.ko (if =m)
  3. insmod mac80211.ko (if =m)
  4. insmod ath.ko
  5. insmod ath9k_hw.ko
  6. insmod ath9k_common.ko
  7. insmod ath9k_htc.ko
     |
     v
[Device userspace]
  plug in TL-WN722N → dmesg: "ath9k_htc: Firmware htc_9271.fw"
  airmon-ng start wlan1 → wlan1mon
  hcitool scan → BT devices
  USB cable to host → /dev/hidg0
```

### Recommended Project Structure (new files for Phase 2)

```
build_nethunter_4.19.sh         # MODIFIED: remove AK3 step, fix CC= on make cmdline, add WLAN_VENDOR_ATH
flash_nethunter.sh              # NEW: ADB-based kernel swap script
magisk-modules/
  nethunter-kernel-modules/
    module.prop                 # Magisk module metadata
    service.sh                  # insmod sequence + firmware deploy
    sepolicy.rule               # SELinux exceptions
    system/
      vendor/
        lib/modules/            # .ko files go here (Magisk overlay → /vendor/lib/modules/)
        firmware/
          ath9k_htc/            # htc_9271.fw, htc_7010.fw go here
```

### Pattern 1: Magisk Module Structure

**What:** Magisk module skeleton that deploys files and runs a service script at boot.
**When to use:** Any time you need persistent kernel module loading + file deployment.

```
# module.prop format (exact, no trailing spaces)
id=nethunter-kernel-modules
name=NetHunter Kernel Modules
version=v1.0
versionCode=1
author=NetHunter
description=ath9k_htc driver + firmware for TL-WN722N v1 (AR9271)

# service.sh — runs as root at Magisk late-start-service
#!/system/bin/sh
MODDIR="${0%/*}"

# 1. Deploy firmware first
FWDIR=/vendor/firmware/ath9k_htc
mkdir -p "$FWDIR"
cp "$MODDIR/system/vendor/firmware/ath9k_htc/htc_9271.fw" "$FWDIR/" 2>/dev/null
cp "$MODDIR/system/vendor/firmware/ath9k_htc/htc_7010.fw" "$FWDIR/" 2>/dev/null

# 2. Load modules in dependency order
MODPATH=/vendor/lib/modules
insmod "$MODPATH/ath.ko"       2>/dev/null || true
insmod "$MODPATH/ath9k_hw.ko"  2>/dev/null || true
insmod "$MODPATH/ath9k_common.ko" 2>/dev/null || true
insmod "$MODPATH/ath9k_htc.ko" 2>/dev/null || true
```

**Note on D-07 vs builtin conflict:** `cfg80211` and `mac80211` are set to `=y` (builtin) in the
current .config — they cannot be insmod'd. Only `ath` and `ath9k_*` need to be deployed as
modules. See Open Questions #1.

### Pattern 2: Build Fix — Clang CC Passthrough

**What:** 4.19 SouthWest kernel requires Clang. `CC=clang-14` in shell env is insufficient — must
be on the `make` command line.
**Problem verified:** Build log shows `aarch64-linux-gnu-gcc: error: unrecognized command-line option '-polly'`.
[VERIFIED: out-los20/nh419_docker_build.log]

```bash
# WRONG (current) — CC in env only, make uses CROSS_COMPILE prefix → GCC
export CC=clang-14
make O="$OUT" -j"$JOBS" Image.gz-dtb

# CORRECT — CC passed on make command line
make O="$OUT" CC=clang-14 LD=ld.lld-14 \
     CLANG_TRIPLE=aarch64-linux-gnu- \
     -j"$JOBS" Image.gz-dtb
```

Alternative if Clang build complexity is too high: add `# CONFIG_LLVM_POLLY is not set` to the
nethunter.config fragment to build with GCC. This loses POLLY optimizations but is simpler.

### Pattern 3: magiskboot Kernel Swap

**What:** Swap kernel in boot.img without touching ramdisk (works on SAR devices).
**When to use:** Every time a new kernel image is flashed.

```bash
# On device via adb shell su -c
BOOT=/dev/block/bootdevice/by-name/boot
WORK=/data/local/tmp

# Backup (ALWAYS do this first)
dd if=$BOOT of=$WORK/boot_backup_$(date +%Y%m%d).img bs=512
# Unpack into $WORK/ → creates: kernel, ramdisk.cpio.gz, dtb, etc.
cd $WORK
/data/adb/magisk/magiskboot unpack boot_backup_*.img
# Replace kernel blob
cp Image.gz-dtb kernel
# Repack → new-boot.img
/data/adb/magisk/magiskboot repack boot_backup_*.img new-boot.img
# Flash
dd if=new-boot.img of=$BOOT bs=512
sync
# If it bootloops, OrangeFox restore sequence:
#   boot into OrangeFox → Advanced → Flash Backup
#   or: adb reboot recovery → dd from sdcard backup
```

**LOS 17.1 boot.img layout note:** LOS 17.1 for lavender uses standard boot image header v1. The
`Image.gz-dtb` format bundles the DTB appended to the compressed kernel image. `magiskboot unpack`
extracts this as a single `kernel` file. The replacement must be `Image.gz-dtb`, not bare `Image`.
[ASSUMED — based on standard lavender boot.img conventions; verify with `magiskboot unpack` output]

### Pattern 4: Config Fragment — Missing Entries

**What:** The current nethunter.config fragment is missing two entries that cause silent failures.

```bash
# ADD to nethunter.config (or to nethunter_extra.config fragment applied first):

# Enables the Atheros vendor tree — without this, ATH9K_HTC is silently disabled by olddefconfig
CONFIG_WLAN_VENDOR_ATH=y

# Build ath9k stack as modules (=m) so service.sh can insmod them
# If these are =y (builtin), they cannot be insmod'd from service.sh
CONFIG_ATH9K_HTC=m
CONFIG_ATH9K_HW=m
CONFIG_ATH9K_COMMON=m
CONFIG_ATH=m

# Disable POLLY if staying with GCC approach (alternative to CC= fix)
# CONFIG_LLVM_POLLY is not set
```

[VERIFIED: CONFIG_WLAN_VENDOR_ATH=not set in out-los20/.config; ATH9K_HTC absent from merged config]

### Anti-Patterns to Avoid

- **`export CC=clang-14` without passing it on make cmdline:** Ineffective. Make uses `$(CROSS_COMPILE)gcc` by default; the env var is ignored unless `CC=` is on the make invocation.
- **Setting `CONFIG_ATH9K_HTC=y` without `CONFIG_WLAN_VENDOR_ATH=y`:** `olddefconfig` silently drops `ATH9K_HTC` because its parent vendor menu is disabled.
- **`insmod cfg80211.ko` when cfg80211=y (builtin):** `insmod` will fail with "File exists" or "Unknown symbol". Only set `=m` symbols need insmod.
- **Flashing bare `Image` instead of `Image.gz-dtb`:** Boot will fail. The lavender boot.img expects `Image.gz-dtb` (gzip-compressed kernel with appended DTB).
- **Using `adb install` path for Magisk module:** Must use `adb push` + `adb shell magisk --install-module /path/to/module.zip` OR push unzipped directory to `/data/adb/modules/nethunter-kernel-modules/` and create `update` file.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Boot image repack | Custom dd/split | magiskboot unpack/repack | Handles compression, magic, checksum, VBMETA |
| SELinux policy injection | Manual policy binary editing | Magisk sepolicy.rule | magiskpolicy handles binary compilation + injection |
| Module dependency resolution | Manual insmod order guessing | `modprobe` (if available) or explicit order from Kconfig | Kconfig `select` directives show exact dep chain |
| Firmware path discovery | Hardcoded paths | `find /data/local/nhsystem -name "htc_9271.fw"` in script | Chroot layout can vary |

---

## Common Pitfalls

### Pitfall 1: CONFIG_LLVM_POLLY=y with GCC cross-compiler

**What goes wrong:** Build fails immediately at `scripts/mod/empty.o` with `unrecognized command-line option '-polly'`. No kernel is produced.
**Why it happens:** The SouthWest-v3.18.2 defconfig sets `CONFIG_LLVM_POLLY=y` (Polly loop optimizer, Clang-only). If `make` resolves `CC` to `aarch64-linux-gnu-gcc`, GCC doesn't understand `-mllvm -polly` flags.
**How to avoid:** Pass `CC=clang-14 LD=ld.lld-14` on the make command line (not just as env vars), OR add `# CONFIG_LLVM_POLLY is not set` to the config fragment.
**Warning signs:** First error in build log is `aarch64-linux-gnu-gcc: error: unrecognized command-line option '-polly'`.
[VERIFIED: out-los20/nh419_docker_build.log]

### Pitfall 2: CONFIG_WLAN_VENDOR_ATH not set

**What goes wrong:** `make olddefconfig` silently discards `CONFIG_ATH=y`, `CONFIG_ATH9K_HTC=y`, etc. Merged .config has no ATH entries.
**Why it happens:** `WLAN_VENDOR_ATH` is a parent bool that gates the entire Atheros menu. If it is `n`, all child configs are disabled regardless of what the merge fragment sets.
**How to avoid:** Add `CONFIG_WLAN_VENDOR_ATH=y` to the nethunter.config fragment before any `ATH*` entries.
**Warning signs:** `find out-los20/modules -name "*ath*"` returns nothing after a successful build. Or in the config verification step: `CONFIG_ATH9K_HTC = NOT SET` even though it was in the fragment.
[VERIFIED: `# CONFIG_WLAN_VENDOR_ATH is not set` in out-los20/.config after merge]

### Pitfall 3: insmod of builtin modules

**What goes wrong:** `service.sh` runs `insmod cfg80211.ko` and fails silently or logs "File exists". If `ath9k_htc.ko` depends on a builtin (=y) symbol, insmod may succeed but with unresolvable symbols.
**Why it happens:** `CONFIG_CFG80211=y` and `CONFIG_MAC80211=y` means those symbols are already in the kernel image. Loading them as modules on top causes kernel to reject the insert.
**How to avoid:** Only insmod modules that are built `=m`. Check `grep "CONFIG_CFG80211\|CONFIG_MAC80211" out-los20/.config` before writing service.sh. If they are `=y`, skip those from the insmod sequence.
**Warning signs:** `dmesg` shows `insmod: ERROR: could not insert module cfg80211.ko: File exists`.

### Pitfall 4: vermagic mismatch

**What goes wrong:** `insmod ath9k_htc.ko` fails with "Invalid module format" or "disagrees about version of symbol".
**Why it happens:** The `.ko` file encodes the kernel version string (vermagic) from build time. If the kernel was rebuilt (even with a trivial change), the vermagic changes and old modules are rejected.
**How to avoid:** Always build modules from the SAME Docker run that produced `Image.gz-dtb`. Never mix modules from one build with the kernel image from another.
**Warning signs:** `dmesg` shows `version magic '4.19.325-cip124-st8-SouthWest-v3.18.2 SMP preempt mod_unload ' should be '...'`.

### Pitfall 5: Boot backup not on /sdcard

**What goes wrong:** Custom kernel bootloops. OrangeFox can auto-restore, but only if a backup exists. `/data/local/tmp` is not accessible from recovery.
**Why it happens:** Boot partition backup is written to /data which is encrypted or unavailable in recovery mode.
**How to avoid:** Always push the boot backup to `/sdcard/` (FAT, readable from recovery):
`cp /data/local/tmp/boot_backup_YYYYMMDD.img /sdcard/`.
**Warning signs:** Device in bootloop, OrangeFox shows "No backup found".

### Pitfall 6: Firmware path under Android vs Linux convention

**What goes wrong:** `ath9k_htc.ko` loads but logs "Direct firmware load for ath9k_htc/htc_9271.fw failed". Adapter not recognized.
**Why it happens:** Linux kernel on Android looks for firmware in `/vendor/firmware/` (Android path), not `/lib/firmware/` (standard Linux path). The ath9k_htc driver requests `ath9k_htc/htc_9271.fw` relative to these roots.
**How to avoid:** Deploy firmware to `/vendor/firmware/ath9k_htc/htc_9271.fw`. This is already specified in D-08.
**Warning signs:** `dmesg | grep ath9k` shows firmware load failure before adapter is named.

### Pitfall 7: HID test requires physical USB cable

**What goes wrong:** `/dev/hidg0` does not appear even after configfs gadget is configured. Test appears to fail.
**Why it happens:** USB gadget stack only enumerates when a physical USB host is connected. No enumeration = no `/dev/hidg0`.
**How to avoid:** HID verification (HID-01, HID-02) MUST be done with device plugged into a USB host (laptop). Cannot be tested over WiFi ADB.
**Warning signs:** `ls /dev/hidg*` returns nothing while testing via WiFi ADB only.

---

## Code Examples

### Verified Config Fragment (corrected)

```bash
# nethunter.config — corrected version
# Source: verified against Kconfig dependency chain in kernel source
# [VERIFIED: Kconfig at Kernel/kernel-lavender-4.19/drivers/net/wireless/ath/]

# === WiFi vendor gate — REQUIRED for all ATH drivers ===
CONFIG_WLAN_VENDOR_ATH=y

# === WiFi Monitor Mode + ath9k_htc (AR9271) — as modules ===
CONFIG_CFG80211=y
CONFIG_CFG80211_WEXT=y
CONFIG_MAC80211=y
CONFIG_WIRELESS_EXT=y
CONFIG_WEXT_CORE=y
CONFIG_WEXT_PROC=y
CONFIG_WEXT_SPY=y
CONFIG_WEXT_PRIV=y
CONFIG_ATH_COMMON=m
CONFIG_ATH=m
CONFIG_ATH9K_HW=m
CONFIG_ATH9K_COMMON=m
CONFIG_ATH9K_HTC=m

# === Disable POLLY if not using full Clang build ===
# (remove this line if passing CC=clang-14 on make cmdline)
# CONFIG_LLVM_POLLY is not set

# === Bluetooth attacks ===
CONFIG_BT_BNEP=y
CONFIG_BT_BNEP_MC_FILTER=y
CONFIG_BT_BNEP_PROTO_FILTER=y
CONFIG_BT_HIDP=y
CONFIG_BT_HS=y
CONFIG_BT_RFCOMM=y

# === USB HID Gadget ===
CONFIG_USB_CONFIGFS_F_HID=y
CONFIG_USB_GADGET=y
CONFIG_USB_CONFIGFS=y

# === Module loading ===
CONFIG_MODULES=y
CONFIG_MODULE_UNLOAD=y
CONFIG_MODVERSIONS=y

# === Packet injection / raw sockets ===
CONFIG_PACKET=y
CONFIG_PACKET_DIAG=y
```

### Corrected make Command

```bash
# Pass CC on command line — required for CONFIG_LLVM_POLLY
# [VERIFIED: needed based on build failure in out-los20/nh419_docker_build.log]
make O="$OUT" \
     CC=clang-14 \
     LD=ld.lld-14 \
     AR=llvm-ar-14 \
     NM=llvm-nm-14 \
     OBJCOPY=llvm-objcopy-14 \
     HOSTCC=clang-14 \
     HOSTLD=ld.lld-14 \
     CLANG_TRIPLE=aarch64-linux-gnu- \
     -j"$JOBS" Image.gz-dtb
```

### Magisk Module service.sh

```bash
#!/system/bin/sh
# service.sh — Magisk late-start-service
# [ASSUMED: Magisk 30.7 service.sh runs as root with MODDIR set to module directory]
MODDIR="${0%/*}"
FWDIR=/vendor/firmware/ath9k_htc
KODIR=/vendor/lib/modules
LOG=/data/local/tmp/nethunter-modules.log

echo "[$(date)] NetHunter module loader starting" >> "$LOG"

# 1. Firmware first (ath9k_htc.ko will request it on load)
mkdir -p "$FWDIR"
cp "$MODDIR/system/vendor/firmware/ath9k_htc/htc_9271.fw" "$FWDIR/" 2>>"$LOG"
cp "$MODDIR/system/vendor/firmware/ath9k_htc/htc_7010.fw"  "$FWDIR/" 2>>"$LOG"

# 2. Load ATH modules (cfg80211/mac80211 are =y builtin, skip them)
for ko in ath ath9k_hw ath9k_common ath9k_htc; do
    if insmod "$KODIR/${ko}.ko" 2>>"$LOG"; then
        echo "[$(date)] insmod $ko: OK" >> "$LOG"
    else
        echo "[$(date)] insmod $ko: FAILED (may already be loaded)" >> "$LOG"
    fi
done

echo "[$(date)] NetHunter module loader done" >> "$LOG"
```

### Magisk module.prop

```
# module.prop
# [CITED: topjohnwu/Magisk docs — module.prop format]
id=nethunter-kernel-modules
name=NetHunter Kernel Modules (ath9k_htc)
version=v1.0
versionCode=1
author=NetHunter Phase 2
description=ath9k_htc + firmware for TL-WN722N v1 (AR9271). Requires 4.19 custom kernel.
```

### Magisk sepolicy.rule (skeleton)

```
# sepolicy.rule — applied by magiskpolicy at Magisk post-fs-data
# [ASSUMED: exact rules depend on denial audit log from first boot; add as needed]
# [CITED: Magisk docs — supported statement types]
# Format: allow <source_type> <target_type>:<class> { <permissions> };

# Allow init/kernel to load modules from /vendor/lib/modules
allow kernel self:capability sys_module;

# Allow service.sh (u:r:magisk:s0 or shell domain) to access configfs
# These rules will need to be expanded based on 'adb shell dmesg | grep avc' output
# Placeholder — actual rules added after first-boot SELinux denial audit
```

### Attack Vector Verification Commands

```bash
# ===== WIFI-01/WIFI-02 =====
# Plug in TL-WN722N v1 (USB OTG)
adb shell dmesg | grep -i "ath9k\|ar9271\|wlan"
# Expected: "ath9k_htc: Firmware htc_9271.fw loaded" or "ar9271 1-1.1:1.0 wlan1"
adb shell ip link show | grep wlan
# Start monitor mode
adb shell su -c "airmon-ng start wlan1"
adb shell su -c "iwconfig wlan1mon"
# Injection test
adb shell su -c "aireplay-ng -9 -e ESSID wlan1mon"

# ===== HID-01/HID-02 ===== (REQUIRES PHYSICAL USB CABLE to laptop/PC)
# Connect device USB to a PC (while WiFi ADB stays active for monitoring)
adb shell ls /dev/hidg*
# Expected: /dev/hidg0
adb shell su -c "/system/xbin/hid-keyboard /dev/hidg0 keyboard 'Hello World'"
# Verify keystrokes appear on connected PC

# ===== BT-01/BT-02 =====
adb shell su -c "hcitool dev"
# Expected: hci0    XX:XX:XX:XX:XX:XX
adb shell su -c "hcitool scan"
# Expected: list of nearby BT device names and MACs
# From chroot:
adb shell su -c "busybox_nh chroot /data/local/nhsystem/kali-arm64 /bin/bash -c 'hcitool scan'"
```

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| AnyKernel3 ZIP flash | magiskboot unpack/repack | Phase 1 finding | SAR devices (ramdisk_size=0) require magiskboot |
| init.d module loading | Magisk module service.sh | Magisk era | Survives OTA, survives Magisk reinstall |
| Permissive SELinux for NetHunter | Enforcing + targeted exceptions | NetHunter 2022+ | Better security posture, targeted rules per tool |
| Firmware in /system/etc/firmware | Firmware in /vendor/firmware | Android 8+ Treble | Treble split: vendor FW must be in /vendor |

**Deprecated/outdated:**
- `init.d` hooks: Not available on LOS 17.1 by default; Magisk service.sh is the correct mechanism.
- `android.hardware.wifi@1.x HAL` for monitor mode: Atheros external USB adapters bypass the HAL entirely (they load as standard Linux mac80211 drivers).

---

## Open Questions

1. **MODULE vs BUILTIN conflict with D-07 insmod sequence** _(ESCALATION REQUIRED: D-07 is a locked decision — planner must not silently deviate; bring back to /gsd-discuss-phase if insmod list must change)_
   - What we know: Current merged .config has `CONFIG_MAC80211=y` and `CONFIG_CFG80211=y` (builtin). D-07 says to insmod `cfg80211.ko → mac80211.ko`. Built-in symbols cannot be insmod'd — this makes the full D-07 insmod sequence physically impossible as written.
   - What's unclear: Should cfg80211/mac80211 be changed to `=m` to allow insmod as D-07 specifies, or should D-07's insmod list be revised to skip builtin modules?
   - Research recommendation: The cleanest path is to build ath9k deps as `=m` but leave `cfg80211=y`/`mac80211=y` as builtin — a module can resolve symbols from a builtin. The insmod sequence would then become: `ath.ko → ath9k_hw.ko → ath9k_common.ko → ath9k_htc.ko` (skipping cfg80211 and mac80211). **However: because D-07 is locked, this change must be confirmed with the user before the plan solidifies.**

2. **CONFIG_LLVM_POLLY fix approach: CC= on cmdline vs disable POLLY**
   - What we know: Build fails without one of these fixes. The SouthWest-v3.18.2 Makefile does NOT use `CC_USING_INTEGRATED_AS` or `LLVM=1` style passthrough — it checks `CONFIG_CC_IS_CLANG` directly. The `AS` variable is not used for integrated assembly in this tree (verified: grep finds no CC_USING_INTEGRATED_AS in Makefile).
   - Prescriptive order: **Try option A first** (simpler, fewer variables): add `# CONFIG_LLVM_POLLY is not set` to nethunter.config fragment — disables POLLY, builds with GCC, no LLVM complexity. **Option B** (if POLLY performance is desired): pass `CC=clang-14 LD=ld.lld-14 AR=llvm-ar-14 NM=llvm-nm-14 OBJCOPY=llvm-objcopy-14 HOSTCC=clang-14 CLANG_TRIPLE=aarch64-linux-gnu-` on every make invocation. Option B is higher complexity but preserves POLLY loop optimizations.
   - Default for plan: Use option A (disable POLLY). The kernel functionality is identical; POLLY only affects loop optimization performance.

3. **Bluetooth stack path: HCI exposure from Linux perspective**
   - What we know: Android BT uses Qualcomm BTFM/slim path internally; `hcitool dev` returned empty on stock kernel. BT_BNEP and BT_HIDP were `NOT SET` on stock 4.4.
   - What's unclear: With `CONFIG_BT_BNEP=y` and `CONFIG_BT_HIDP=y` in 4.19 kernel, will `hcitool dev` expose `hci0` without additional userspace setup (hciattach/btattach)?
   - Recommendation: After 4.19 kernel boots, run `adb shell dmesg | grep -i bluetooth` and `adb shell su -c 'hcitool dev'`. If hci0 doesn't appear, may need `hciattach /dev/ttyHSL0 any` from chroot. Document in plan as a contingency step.

4. **boot.img header version and DTB placement**
   - What we know: LOS 17.1 for lavender should use boot header v1 or v2. `magiskboot unpack` will reveal actual layout.
   - What's unclear: Whether the DTB is embedded in `Image.gz-dtb` or extracted as a separate `dtb` file.
   - Recommendation: `flash_nethunter.sh` should log the `magiskboot unpack` output listing all extracted files. If a separate `dtb` is found, do NOT replace it; only replace `kernel`.

---

## Runtime State Inventory

> Phase 2 involves flashing a new kernel and deploying Magisk modules. Relevant runtime state:

| Category | Items Found | Action Required |
|----------|-------------|-----------------|
| Stored data | Boot partition at /dev/block/bootdevice/by-name/boot contains current 4.4 kernel | Backup before flash: `dd if=BOOT of=/sdcard/boot_backup.img` |
| Live service config | Magisk 30.7 installed and active at /data/adb/magisk/ | No config change needed; module installation via magisk --install-module |
| OS-registered state | None — no Task Scheduler/systemd equivalent on Android | None |
| Secrets/env vars | None relevant to this phase | None |
| Build artifacts | out-los20/.config has failed 4.19 merge state; out-los20/arch/arm64/boot/ has old 4.4 images | `make mrproper` in Docker before rebuild to clear stale state |

---

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | bash scripts + ADB shell commands (no unit test framework — hardware integration tests only) |
| Config file | none |
| Quick run command | `adb shell su -c "uname -r"` (kernel version check) |
| Full suite command | `./verify_attack_vectors.sh` (to be created in Wave 0) |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| WIFI-01 | USB adapter enters monitor mode | integration | `adb shell su -c "airmon-ng start wlan1 && iwconfig wlan1mon"` | No — Wave 0 |
| WIFI-02 | Packet injection verified | integration | `adb shell su -c "aireplay-ng -9 -e test wlan1mon"` | No — Wave 0 |
| HID-01 | /dev/hidg0 appears with USB cable | integration | `adb shell ls /dev/hidg0` (requires physical cable) | No — Wave 0 |
| HID-02 | hid-keyboard sends keystrokes | manual | Physical test only — cannot automate via ADB | N/A — manual |
| BT-01 | BT configs in kernel | smoke | `adb shell su -c "zcat /proc/config.gz | grep BT_BNEP"` | No — Wave 0 |
| BT-02 | hcitool scan works from chroot | integration | `adb shell su -c "hcitool scan"` | No — Wave 0 |
| BT-03 | BadBT emulation | manual | Physical test only after BT-02 passes | N/A — manual |
| SYS-01 | SELinux enforcing + no denials for NetHunter ops | smoke | `adb shell getenforce && adb shell dmesg | grep avc | wc -l` | No — Wave 0 |

### Sampling Rate

- **Per task commit:** `adb shell su -c "uname -r"` — verify kernel version after flash
- **Per wave merge:** Run verify_attack_vectors.sh for the vectors completed in that wave
- **Phase gate:** All automated tests pass + HID-02 and BT-03 manually confirmed before `/gsd-verify-work`

### Wave 0 Gaps

- [ ] `scripts/verify_attack_vectors.sh` — covers WIFI-01, WIFI-02, BT-01, BT-02, SYS-01
- [ ] HID-02 and BT-03 marked manual in test plan — document physical test procedure
- [ ] Boot backup verification step in flash_nethunter.sh

---

## Security Domain

> SYS-01 requires SELinux enforcing with targeted exceptions.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | — |
| V3 Session Management | no | — |
| V4 Access Control | yes | SELinux policy (magiskpolicy) |
| V5 Input Validation | no | — |
| V6 Cryptography | no | — |

### Known Threat Patterns for Android + NetHunter Stack

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Overly broad SELinux allow rules (domain=*) | Elevation of Privilege | Target specific source/target types; never use wildcards |
| World-readable .ko files in /vendor/lib/modules | Tampering | Magisk module overlay sets permissions; verify 644 root:root |
| Cleartext firmware over ADB push | Spoofing | ADB is local/WiFi LAN in lab setup; acceptable for lab use |
| insmod of unsigned modules | Tampering | Android 10 does not enforce module signing by default on non-GKI kernels |

**SELinux rule development process:**
1. Boot with new kernel + Magisk module
2. Run each attack vector
3. Collect denials: `adb shell dmesg | grep 'avc: denied'`
4. Translate denials to allow rules using: `adb shell dmesg | grep 'avc:' | audit2allow`
5. Add minimal required rules to `sepolicy.rule`
6. Reboot and re-test
[ASSUMED: audit2allow available in Kali chroot at /usr/sbin/audit2allow]

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | `magiskboot unpack` on LOS 17.1 lavender boot.img extracts `kernel` as a single blob (Image.gz-dtb) | Pattern 3 | If DTB is separate, flashing Image.gz-dtb as kernel blob would break boot; mitigation: log unpack output |
| A2 | Magisk 30.7 service.sh runs with MODDIR set to the module directory | Code Examples | service.sh paths would be wrong; mitigation: test with echo $MODDIR in service.sh |
| A3 | `CONFIG_BT_BNEP=y` + `CONFIG_BT_HIDP=y` is sufficient for hcitool dev to expose hci0 without hciattach | Open Questions #3 | hcitool dev might remain empty; mitigation: check dmesg for BT devices after boot |
| A4 | audit2allow is available in Kali chroot for SELinux rule development | Security Domain | SELinux rule generation would be manual; mitigation: `apt install policycoreutils` in chroot |
| A5 | ath9k_htc module can be built `=m` against mac80211=y (builtin) and properly load | Pattern 1 | insmod could fail with symbol resolution errors; Kconfig shows this is supported (tristate + depends on MAC80211); post-build smoke check: `modinfo ath9k_htc.ko` should list mac80211 in `depends:` field |

---

## Sources

### Primary (HIGH confidence)
- `out-los20/nh419_docker_build.log` — verified build failure and config merge results
- `out-los20/.config` — verified merged config state (WLAN_VENDOR_ATH, LLVM_POLLY, MAC80211)
- `Kernel/kernel-lavender-4.19/drivers/net/wireless/ath/ath9k/Kconfig` — verified ATH9K_HTC dep chain
- `Kernel/kernel-lavender-4.19/Makefile` lines 709-719 — verified POLLY flag behavior
- `.planning/phases/01-kernel-foundation/01-03-SUMMARY.md` — verified stock kernel gap analysis
- `02-CONTEXT.md` — locked decisions

### Secondary (MEDIUM confidence)
- [CITED: Magisk module developer guide — module.prop format, service.sh semantics](https://topjohnwu.github.io/Magisk/guides.html)
- [CITED: kernel.org — ath9k_htc driver firmware path conventions]

### Tertiary (LOW confidence — marked ASSUMED)
- boot.img header v1 layout for LOS 17.1 lavender — standard platform assumption, unverified this session

---

## Metadata

**Confidence breakdown:**
- Build fix (Clang CC, WLAN_VENDOR_ATH): HIGH — verified from build log and .config files
- magiskboot swap: HIGH — confirmed working per Phase 1 memory and project notes
- Magisk module structure: MEDIUM — standard pattern, Magisk 30.7 docs not fetched this session
- SELinux rules: LOW — skeleton only; actual rules require first-boot denial log
- Bluetooth HCI exposure: LOW — untested with 4.19 kernel, Android BT stack is complex

**Research date:** 2026-04-19
**Valid until:** 2026-05-19 (30 days — stable platform, Magisk API stable)
