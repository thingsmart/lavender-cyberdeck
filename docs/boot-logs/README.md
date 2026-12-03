# Boot logs (pstore console-ramoops)

Kernel console of the failed test boots, read after the reboot from `/sys/fs/pstore/console-ramoops*`.
They document the problems fixed by `patches/kernel/` and the build fragment:

| File | ROM | End of the log | Fixed by |
|---|---|---|---|
| `ramoops_419_boot1.txt` | LOS 17.1 | watchdog bite at 5 s (IPA probe failures) | `swiotlb=1` removed from the boot header cmdline (`flash_nethunter.sh`) |
| `ramoops_419_boot2-4.txt` | LOS 17.1 | init reboots to `bootloader` at ~11 s | binderfs off (build fragment), printk filter fix (patch 0003) to see init's logs |
| `ramoops_419_boot5.txt` | LOS 17.1 | init reboots to `recovery` at 38 s (vold FBE `ice`) | not fixable on LOS 17.1: ROM switched to crDroid 14 |
| `ramoops_crd_419_boot1.txt` | crDroid 14 | watchdog bite at 13 s (root mount, `skip_initramfs`) | `CONFIG_INITRAMFS_IGNORE_SKIP_FLAG` (patch 0004) |
| `ramoops_crd_419_boot2-3.txt`, `ramoops_crdroid14_bootloop.txt` | crDroid 14 | no pstore record | DT early-mount fstab removed (patch 0004), qcacld built in |
