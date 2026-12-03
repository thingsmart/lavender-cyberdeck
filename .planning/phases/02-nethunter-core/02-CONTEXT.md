# Phase 2: NetHunter Core - Context

**Gathered:** 2026-04-19
**Status:** Ready for planning

<domain>
## Phase Boundary

Build and flash the 4.19 kernel with NetHunter patches, deploy ath9k_htc modules + firmware via a Magisk module, apply SELinux policies, and verify all three attack vectors: WiFi USB monitor mode, HID keyboard emulation, and Bluetooth hcitool scan.

Phase 2 is complete when all 3 attack vectors are verified working on device.

</domain>

<decisions>
## Implementation Decisions

### Kernel Deployment

- **D-01:** Use **magiskboot** to swap the kernel — NOT AnyKernel3 ZIP. AnyKernel3 aborts on this device (`ramdisk_size=0`, SAR layout).
- **D-02:** Create a separate **`flash_nethunter.sh`** script that handles ADB + magiskboot unpack/repack. Keep `build_nethunter_4.19.sh` as the build script only (clean separation).
- **D-03:** **Remove AnyKernel3 ZIP output** from the build script. It cannot be flashed and causes confusion. Build script should output only `Image.gz-dtb` + modules.
- **D-04:** magiskboot path on device: `/data/adb/magisk/magiskboot`. Boot partition: `/dev/block/bootdevice/by-name/boot` (no A/B slots).

### Module Loading

- **D-05:** Package `.ko` files in a **Magisk module** with a `service.sh` that `insmod`s them at boot. Survives reboots automatically.
- **D-06:** Module location on device: **`/vendor/lib/modules/`** via Magisk overlay.
- **D-07:** Load order matters — insmod in sequence: `cfg80211.ko` → `mac80211.ko` → `ath.ko` → `ath9k_common.ko` → `ath9k_htc.ko`.

### ath9k_htc Firmware

- **D-08:** Deploy `htc_9271.fw` (and `htc_7010.fw`) to **`/vendor/firmware/`** via the same Magisk module that handles `.ko` files — one module, two jobs.
- **D-09:** Source firmware from the **Kali chroot** — the `linux-firmware` package is already installed. Extract from `/data/local/nhsystem/kali-arm64/usr/lib/firmware/ath9k_htc/` on device.
- **D-10:** Firmware must be present before `ath9k_htc.ko` is loaded — Magisk module `service.sh` should copy firmware first, then insmod.

### SELinux

- **D-11:** **Stay SELinux enforcing** — add Magisk `sepolicy.rule` exceptions for NetHunter operations (insmod, configfs HID gadget access, hciattach, USB OTG).
- **D-12:** Do NOT use `androidboot.selinux=permissive` in kernel cmdline. Enforcing with targeted exceptions is the target state.

### Phase Completion Criteria

- **D-13:** Phase 2 ends when **all 3 attack vectors are verified**:
  1. WiFi USB monitor mode — TL-WN722N v1 recognized (`dmesg` shows AR9271), `airmon-ng start wlan1` succeeds, `iwconfig wlan1mon` shows monitor mode
  2. HID keyboard emulation — `/dev/hidg0` appears when USB cable connected to target host, `hid-keyboard` sends keystrokes
  3. Bluetooth — `hcitool dev` shows hci0, `hcitool scan` finds nearby devices from chroot

### Claude's Discretion

- Exact Magisk module structure (META-INF, module.prop format) — standard Magisk module layout
- Whether cfg80211/mac80211 ship as separate `.ko` or if ath9k_htc bundles them — verify after build
- Specific SELinux domains to target (insmod domain, netd, etc.) — figure out from SELinux denial logs during testing
- Boot backup strategy in `flash_nethunter.sh` — include `dd` backup of current boot before swap

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Kernel Build

- `build_nethunter_4.19.sh` — existing Docker build script; produces Image.gz-dtb + modules. Phase 2 modifies to remove AnyKernel3 ZIP output.
- `out-los20/.config` — current kernel config with NetHunter patches applied (MAC80211, ATH9K_HTC, BT_BNEP, BT_HIDP, CFG80211_WEXT all `=y`)
- `Kernel/kernel-lavender-4.19/` — kernel source (4.19.325-SouthWest-v3.18.2)

### Flash Method

- Memory: magiskboot kernel swap method (from project memory — AnyKernel3 confirmed broken)
  ```
  dd if=/dev/block/bootdevice/by-name/boot of=boot_backup.img
  magiskboot unpack boot_backup.img
  cp new-kernel.img kernel
  magiskboot repack boot_backup.img new-boot.img
  dd if=new-boot.img of=/dev/block/bootdevice/by-name/boot
  ```
- `magiskboot` path: `/data/adb/magisk/magiskboot`

### Firmware Source

- Device path: `/data/local/nhsystem/kali-arm64/usr/lib/firmware/ath9k_htc/htc_9271.fw`
- Alternative: `/data/local/nhsystem/kali-arm64/lib/firmware/ath9k_htc/`

### Phase 1 Outputs

- `.planning/phases/01-kernel-foundation/01-03-SUMMARY.md` — attack vector baseline (what works/blocked on stock 4.4 kernel)
- `.planning/phases/01-kernel-foundation/01-02-SUMMARY.md` — build pipeline decisions (macOS case-sensitivity fixes, DSCP/TCPMSS disabled)

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets

- `build_nethunter_4.19.sh` — Full Docker build pipeline already written. Step 4 applies nethunter.config fragment. Step 7 creates AnyKernel3 ZIP (to be removed per D-03).
- `out-los20/anykernel3-lavender/anykernel.sh` — contains correct boot partition and device config; can be referenced for device params in `flash_nethunter.sh`.
- `scripts/fix_chroot_apt.sh` — pattern for ADB + chroot scripts; reuse style for `flash_nethunter.sh`.

### Established Patterns

- Docker build uses `ubuntu:22.04` with `gcc-aarch64-linux-gnu`, volume-mounts `/work` → project root
- Build script uses heredoc (`cat > /tmp/docker_nh419_build.sh << 'EOFSCRIPT'`) to inject build logic into container
- ADB connection: WiFi ADB at `192.168.1.50:5555`; USB also available

### Integration Points

- Magisk module goes to `/data/adb/modules/` on device — push via ADB then `adb shell magisk --install-module`
- Module `service.sh` runs as root at boot (Magisk late-start service)
- `sepolicy.rule` in Magisk module root applies SELinux rules via `magiskpolicy --apply`

</code_context>

<specifics>
## Specific Ideas

- `flash_nethunter.sh` should: (1) check `adb devices`, (2) backup boot partition, (3) push Image.gz-dtb, (4) run magiskboot unpack/repack on device via `adb shell su -c`, (5) flash new boot, (6) reboot and wait for reconnect, (7) verify `uname -r` shows 4.19.x
- Magisk module name: `nethunter-kernel-modules` — keeps it clearly associated with the kernel flash
- The chroot firmware path should be verified before build: `adb shell find /data/local/nhsystem -name "htc_9271.fw"` — if not present, `apt install linux-firmware` in chroot first

</specifics>

<deferred>
## Deferred Ideas

- RTL8188EUS driver for TL-WN722N v2/v3 → Phase 3 (External WiFi Drivers)
- 5GHz adapter support (RTL8812AU) → v2 requirements, out of current scope
- Full NetHunter AnyKernel3 packaging (NH-01, NH-02) → Phase 4 (System Integration)
- ath9k regulatory domain override (TX power limits) → can be revisited in Phase 3 if needed
- BadBT full keyboard injection test against real target → post-Phase 2 if BT scan works

</deferred>

---

*Phase: 02-nethunter-core*
*Context gathered: 2026-04-19*
