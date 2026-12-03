---
phase: 02-nethunter-core
plan: 01
status: complete
completed: 2026-12-01
requirements: [WIFI-01, WIFI-02, BT-01]
key_files:
  modified:
    - build_nethunter_4.19.sh
    - .gitignore
    - README.md
    - Kernel/kernel-lavender-4.19/fs/nfs/read.c   # nested repo commit 11f6bc699085
  created:
    - docker/Dockerfile.builder
    - out-los20/arch/arm64/boot/Image.gz-dtb
    - out-los20/modules/lib/modules/4.19.325-cip124-st8-SouthWest-v3.18.2/
---

# Plan 02-01 Summary: 4.19 NetHunter kernel + ath9k_htc modules

## Result

| Artifact | Value |
|---|---|
| Kernel | `out-los20/arch/arm64/boot/Image.gz-dtb`, 13 MB |
| Version | `4.19.325-cip124-st8-SouthWest-v3.18.2 (nethunter@lavender)`, GCC 11.4.0 |
| Modules | `ath.ko`, `ath9k_hw.ko`, `ath9k_common.ko`, `ath9k_htc.ko`, vermagic matches kernel, `modversions` |
| Config | MODULES, MAC80211, CFG80211_WEXT, WLAN_VENDOR_ATH, BT_BNEP, BT_HIDP, BT_RFCOMM, USB_CONFIGFS_F_HID, NFS_FS = y; ATH9K_HTC = m; CC_WERROR, LLVM_POLLY off |
| Incremental rebuild | ~4 min (kernel) with ccache |

## Deviations from plan

- **Toolchain stays GCC 11**, not `CC=clang-14` as the plan's artifact note said. The old script exported clang vars that the kernel Makefile ignored, so it was always GCC. Root cause of the GCC errors was `CONFIG_CC_WERROR=y` in the Clang-tuned `lavender_defconfig`; disabled in the fragment, replacing per-warning `-Wno-error=` KCFLAGS.
- **`CONFIG_NETWORK_FILESYSTEMS=y` added**: the defconfig disables the menu, so NFS_FS was silently dropped in every previous build (found by the new fail-fast config check).
- **Kernel source fix**: `fs/nfs/read.c` `readpage_async_filler` had a post-4.19 `struct file *` signature while `pagemap.h` was reverted to `filler_t(void *, ...)`; restored the 4.19 signature.
- `cfg80211`/`mac80211` are built-in (`=y`), so D-07's insmod order reduces to `ath → ath9k_hw → ath9k_common → ath9k_htc`.

## Script improvements (beyond plan)

`set -euo pipefail` host + container, fail-fast config and module checks, incremental builds (`CLEAN=1`), `JOBS`, `REBUILD_IMAGE`, fixed Docker names (image `nethunter-lavender-builder:22.04`, container `nh419-lavender-build`, volume `nh-lavender-ccache`), generated files in `out-los20/.build/`.

## Open risk for 02-02

Boot of the 4.19 SouthWest kernel on LineageOS 17.1 (Android 10 vendor) is unverified. Keep the boot backup; OrangeFox restores stock boot on bootloop.
