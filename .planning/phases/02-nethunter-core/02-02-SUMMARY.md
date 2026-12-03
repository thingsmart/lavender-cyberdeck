---
phase: 02-nethunter-core
plan: 02
status: complete
completed: 2026-12-01
requirements: [SYS-01, SYS-02]
key_files:
  created:
    - flash_nethunter.sh
  modified:
    - build_nethunter_4.19.sh
    - Kernel/kernel-lavender-4.19 (commits fda018bd9e70, 5ab2830df83f)
---

# Plan 02-02 Summary: flash the 4.19 kernel

## Result

Device: **crDroid 14 v10.11 (Android 14)** + Magisk 31.1 + **our kernel `4.19.325-cip124-st8-SouthWest-v3.18.2`**,
flashed permanently with `flash_nethunter.sh`. Verified: boot completes, root (`u:r:magisk:s0`), SELinux
Enforcing, internal WiFi `wlan0` scans, Bluetooth on, USB gadget `hid.usb0` present, NetHunter configs in
`/proc/config.gz`. Recovery: OrangeFox R12.0 `kernel_419` (reads Android 14 FBE).

## Major deviation: base ROM LOS 17.1 → crDroid 14

Testing with `fastboot boot` (nothing written) on LOS 17.1 found, in order:

| Symptom | Cause | Fix |
|---|---|---|
| panic 0.35 s in `ipa_assert` (dma_map_single failed) | stock cmdline `swiotlb=1` (4.4-tuned) | flash script drops it |
| init reboots to bootloader, servicemanager EBADF | `CONFIG_ANDROID_BINDERFS=y` → no /dev/binder misc devices | binderfs off |
| no init logs at all | inverted `/dev/kmsg` filter in printk.c | kernel fix |
| `vdc cryptfs enablefilecrypto` fails | LOS 17.1 `fileencryption=ice` needs `inlinecrypt` on 4.19; patching risked corrupting /data | **user chose to move to a native 4.19 ROM** |

crDroid 13 turned out to be 4.4 (Mimir); crDroid 14 and LOS 21 ship San-Kernel 4.19.32x. On crDroid 14:

| Symptom | Cause | Fix |
|---|---|---|
| panic "Unable to mount root fs" | bootloader appends `skip_initramfs`, our kernel obeyed it | `CONFIG_INITRAMFS_IGNORE_SKIP_FLAG` (rewrite → `want_initramfs`, like San-Kernel) |
| stuck on Redmi logo ~1 min, silent reset | DT early-mount fstab made first-stage init mount raw `vendor` (now in retrofit super) | `/delete-node/ fstab` in lavender-base.dtsi |
| no `wlan0` | `CONFIG_QCA_CLD_WLAN` off in lavender_defconfig | built in |

## Install notes learned

- OrangeFox R11.1_5_A12 does not create `/dev/block/by-name/super` → crDroid zip failed on `update_dynamic_partitions`; workaround `ln -s /dev/block/mmcblk0p63 /dev/block/by-name/super`, real fix OrangeFox R12.0 kernel_419.
- Format Data **after** flashing the ROM (first boot looped otherwise).
- Old recovery cannot decrypt A14 FBE → Magisk via app "patch a file" + `fastboot flash boot`.
- `adb reboot recovery` on this device lands in Android; enter recovery with Power+Vol Up.
- magiskboot splits the stock appended-DTB kernel into `kernel` + `kernel_dtb`; `kernel_dtb` must be removed before repack.
- qcacld creates `wlan0`, `wlan1`, `p2p0`: an external USB adapter will be `wlan2`.

## Backups

`backups/boot_crdroid14_v10.11_stock.img` (ROM stock), `backups/boot_crdroid14_magisk30.7.img`,
`backups/boot_backup_20261201_030833.img` (crDroid + Magisk 31.1 before our kernel).
Restore: `fastboot flash boot <img>`.
