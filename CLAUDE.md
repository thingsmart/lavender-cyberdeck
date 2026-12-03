# CLAUDE.md

Guidance for Claude Code in this repository.

## Project

Kali NetHunter on the Xiaomi Redmi Note 7 (**lavender**, SDM660, arm64, no A/B) — dedicated lab/pentest device.
Current stack (since 2026-12-01): **crDroid 14 v10.11** (Android 14, retrofit dynamic partitions) +
**OrangeFox R12.0 kernel_419** + **Magisk 31.1** + our kernel **4.19.325-cip124-st8-SouthWest-v3.18.2** +
**NetHunter 2026.3** generic arm64 full + Magisk module `nethunter-kernel-modules` (ath9k_htc, btusb, firmware).

The LineageOS 17.1 / kernel 4.4 era is over: its scripts and docs are in `legacy/` — do not use them.

## Build

```bash
./build_nethunter_4.19.sh     # kernel: pix106 SouthWest 4.19 @ pinned commit + patches/kernel/*.patch
./build_ath9k_module.sh       # Magisk module zip for the built kernel.release
```
- Runs in Docker (`nethunter-lavender-builder:22.04`, GCC 11 + ccache). Source and O= tree live in Docker
  volumes `nh-lavender-src` / `nh-lavender-out` because the kernel has file names differing only in case
  (`xt_TCPMSS.c`/`xt_tcpmss.c`) and macOS APFS is case-insensitive. **Never build the kernel from a checkout on
  the Mac filesystem.** Only artifacts are exported to `out-los20/` (`Image.gz-dtb`, `.config`,
  `Module.symvers`, `modules/`, `include/config/kernel.release`, `BUILD_INFO.txt`).
- Kernel changes: edit in the volume checkout or in `Kernel/kernel-lavender-4.19` (local git repo, ignored),
  then regenerate `patches/kernel/` with `git format-patch <base>`; the build re-applies patches when they change.
- Config: `lavender_defconfig` + fragment written by the build script (`out-los20/.build/nethunter.config`);
  critical symbols are checked before compiling.

## Flash and verify

```bash
./flash_nethunter.sh                 # magiskboot kernel swap on the device (backup, sha check, reboot, verify)
scripts/verify_wifi_bt.sh [--inject] [--bt-scan]   # on-device checks, exit code = FAIL count
```
- **Never AnyKernel3.** Kernel swap only via magiskboot (`flash_nethunter.sh`); test with `fastboot boot` first.
- A new kernel needs the Magisk module rebuilt and reinstalled (insmod only if `kernel.release` matches; check
  `Module.symvers` if reusing modules).
- Full from-scratch procedure: `docs/REBUILD-FROM-ZERO.md`. Runbooks: `docs/RUNBOOK-WIFI.md`, `docs/RUNBOOK-BT-HID.md`.

## Device facts

- USB WiFi (TL-WN722N v1) is `wlan2`: qcacld (built in) owns `wlan0`, `wlan1`, `p2p0`.
- Internal Bluetooth is not an HCI device for Linux: Kali tools need a USB dongle (`hci0` via btusb).
- SELinux Permissive is accepted (NetHunter app sets it).
- Chroot: `/data/local/nhsystem/kali-arm64`, enter with `busybox_nh chroot`.
- `adb reboot recovery` lands in Android: the user enters recovery with Power + Vol Up.
- Root grants are a user action in Magisk → Superuser; do not edit Magisk's database.

## Working rules

- The user does on-device steps from precise numbered instructions; keep backups minimal and useful.
- Commit only the files you changed — never `git commit -a`. Commits are GPG-signed (run git commit outside the sandbox).
- Planning lives in `.planning/` (GSD): STATE.md, REQUIREMENTS.md, ROADMAP.md, phase summaries.
