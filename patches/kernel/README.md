# Kernel patches — GPL-2.0-only

Modifications to the Linux kernel, applied by `build_nethunter_4.19.sh` on top of
[pix106/android_kernel_xiaomi_southwest-4.19](https://github.com/pix106/android_kernel_xiaomi_southwest-4.19)
@ `14aecc1db036ed0a442bd7671d2559f69ac591ba`. Like the kernel itself they are licensed under the
**GNU General Public License version 2** (see `COPYING` in the kernel source).

| Patch | What it does |
|---|---|
| 0001 | `CONFIG_MSM_PIL_MSS_QDSP6V5=y` in `lavender_defconfig` (ADSP firmware loading) |
| 0002 | NFS: restore the 4.19 `filler_t` signature of `readpage_async_filler` (GCC build fix) |
| 0003 | printk: fix the inverted userspace kmsg filter that hid init's logs |
| 0004 | boot on Android 14 dynamic-partition ROMs (crDroid 14): `CONFIG_INITRAMFS_IGNORE_SKIP_FLAG`, no DT early-mount fstab |
| 0005 | sdhci-msm: treat a missing `core_reset` as optional |

To change them: commit in a kernel checkout, then `git format-patch -o patches/kernel 14aecc1db036` (see README §15).
