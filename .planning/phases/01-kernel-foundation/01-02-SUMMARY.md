---
phase: 01-kernel-foundation
plan: 02
subsystem: kernel-compilation
tags: [kernel, clang, anykernel3, build, docker]
dependency_graph:
  requires: [01-01]
  provides: [compiled-kernel-image, flashable-zip]
  affects: [01-03]
tech_stack:
  added: []
  patterns: [docker-kernel-build, anykernel3-packaging]
key_files:
  created:
    - out-los20/arch/arm64/boot/Image.gz-dtb
    - out-los20/anykernel3-lavender/anykernel.sh
    - out-los20/los20-stock-kernel-lavender-20260406.zip
    - out-los20/BUILD_INFO.txt
  modified:
    - Kernel/kernel-lavender-4.19/arch/arm64/configs/lavender_defconfig
    - Kernel/kernel-lavender-4.19/include/linux/netfilter_ipv4/ipt_TTL.h
    - Kernel/kernel-lavender-4.19/include/linux/netfilter_ipv6/ip6t_HL.h
    - scripts/build-kernel-los20.sh
decisions:
  - "All drivers built-in (no loadable modules) acceptable for stock kernel build"
  - "Disable NETFILTER_XT_TARGET_DSCP and TCPMSS due to macOS case-insensitive filesystem collision"
  - "Fix combined ipt_TTL.h / ip6t_HL.h headers to cover both TARGET and MATCH on macOS"
metrics:
  duration: 60min
  completed: 2026-04-06
  tasks_completed: 2
  tasks_total: 2
  files_created: 4
  files_modified: 4
---

# Phase 01 Plan 02: Kernel Compilation and AnyKernel3 Packaging Summary

Stock 4.19.325 kernel compiled with Clang 14 in Docker, packaged into a lavender-specific AnyKernel3 flashable ZIP ready for OrangeFox flashing.

## Objective

Compile the stock LOS 20 kernel (4.19.325) using the Docker build environment from Plan 01, build all modules, and package everything into a flashable ZIP. This proves the 4.19 kernel source compiles cleanly with Clang 14 before NetHunter patches are applied in Phase 2.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | Kernel compilation in Docker | 252d980 | out-los20/arch/arm64/boot/Image.gz-dtb |
| 2 | Package AnyKernel3 flashable ZIP | b52f7b4 | out-los20/los20-stock-kernel-lavender-20260406.zip |

## Artifacts

| Artifact | Size | Notes |
|----------|------|-------|
| `out-los20/arch/arm64/boot/Image.gz-dtb` | 12MB | gzip compressed kernel + DTB |
| `out-los20/los20-stock-kernel-lavender-20260406.zip` | 12MB | AnyKernel3 flashable ZIP |
| `out-los20/BUILD_INFO.txt` | — | Build documentation |

### Kernel Version String
```
Linux version 4.19.325-cip124-st8-SouthWest-v3.18.2 (nethunter@lavender)
(Ubuntu clang version 14.0.0-1ubuntu1.1, Ubuntu LLD 14.0.0) #2 SMP PREEMPT
```

### AnyKernel3 Configuration
- `device.name1=lavender` — device check passes
- `block=/dev/block/bootdevice/by-name/boot` — correct boot partition
- `is_slot_device=0` — non-A/B partition scheme
- `supported.versions=13` — Android 13 / LOS 20

## Verification Results

| Check | Result |
|-------|--------|
| Kernel image format (gzip) | PASS |
| Kernel version contains 4.19 | PASS |
| Compiler string contains clang | PASS |
| Image size >10MB | PASS (12MB) |
| anykernel.sh has device.name1=lavender | PASS |
| anykernel.sh has correct boot partition | PASS |
| anykernel.sh has is_slot_device=0 | PASS |
| ZIP integrity (no errors) | PASS |
| ZIP contains META-INF | PASS |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Disabled NETFILTER_XT_TARGET_DSCP in defconfig**
- **Found during:** Task 1 (first build attempt)
- **Issue:** `make` reported "No rule to make target 'net/netfilter/xt_DSCP.o'". On macOS, `xt_DSCP.c` (TARGET) and `xt_dscp.c` (MATCH) collapse to the same file. Linux (Docker) only sees `xt_dscp.c`, so `xt_DSCP.c` is missing.
- **Fix:** Set `CONFIG_NETFILTER_XT_TARGET_DSCP=n` in `lavender_defconfig`
- **Files modified:** `Kernel/kernel-lavender-4.19/arch/arm64/configs/lavender_defconfig`
- **Commit:** submodule commit in `Kernel/kernel-lavender-4.19`

**2. [Rule 1 - Bug] Disabled NETFILTER_XT_TARGET_TCPMSS in defconfig**
- **Found during:** Task 1 (second build attempt)
- **Issue:** Same case-sensitivity collapse for `xt_TCPMSS.c` / `xt_tcpmss.c`
- **Fix:** Set `CONFIG_NETFILTER_XT_TARGET_TCPMSS=n` in `lavender_defconfig`
- **Files modified:** `Kernel/kernel-lavender-4.19/arch/arm64/configs/lavender_defconfig`

**3. [Rule 1 - Bug] Fixed ipt_TTL.h / ip6t_HL.h combined headers**
- **Found during:** Task 1 (third build attempt)
- **Issue:** `xt_hl.c` failed to compile with "incomplete definition of type 'struct ipt_ttl_info'". The file `include/linux/netfilter_ipv4/ipt_TTL.h` contains only TARGET definitions, but `xt_hl.c` includes `ipt_ttl.h` and needs MATCH definitions (`struct ipt_ttl_info`, `IPT_TTL_EQ/NE/LT/GT`). On Linux, the file is found via the `linux/` include path (with TARGET-only content) rather than the `uapi/` path (with MATCH content).
- **Fix:** Updated `ipt_TTL.h` and `ip6t_HL.h` to include both TARGET and MATCH definitions
- **Files modified:** `include/linux/netfilter_ipv4/ipt_TTL.h`, `include/linux/netfilter_ipv6/ip6t_HL.h`

**4. [Rule 2 - Missing functionality] Docker not started automatically**
- **Found during:** Task 1 start
- **Issue:** Docker was not running when build was attempted
- **Fix:** Opened Docker Desktop via `open -a Docker` and verified readiness before proceeding
- **Impact:** No file changes, ~10s delay

**5. [Observation] Zero loadable kernel modules**
- **Found during:** Task 1 verification
- **Issue (non-blocking):** All configs are built-in (=y), no loadable modules (=m). 0 .ko files produced.
- **Assessment:** Expected for this defconfig. Not a build error.
- **Plan impact:** AnyKernel3 modules directory is empty — correct for this stock build.

### Root Cause Analysis

The kernel source repository (pix106/android_kernel_xiaomi_southwest-4.19) was cloned on a macOS case-insensitive filesystem. Several netfilter source files exist in two case variants (e.g., `xt_DSCP.c` for TARGET and `xt_dscp.c` for MATCH) but macOS stores them as a single file. When Docker mounts the source volume on Linux (case-sensitive), only the lowercase variant is visible, breaking the build for the uppercase TARGET variants.

**Impact on NetHunter:** The disabled configs (`NETFILTER_XT_TARGET_DSCP`, `NETFILTER_XT_TARGET_TCPMSS`) are not required for NetHunter attack capabilities. These will be handled either by disabling permanently or by creating explicit source files in the NetHunter patches phase.

## Decisions Made

| Decision | Rationale |
|----------|-----------|
| All drivers built-in acceptable | Stock kernel without loadable modules is valid for Phase 2 baseline — NetHunter phase will add module configs |
| Disable DSCP/TCPMSS targets | These netfilter targets are not needed for NetHunter (packet marking, MSS clamping). Packet injection uses raw sockets, not these targets. |
| Combined ipt_TTL.h header approach | Avoids modifying build scripts or disabling TTL match; keeps both TARGET and MATCH usable from single file on macOS |

## Next Steps

- Plan 01-03: Flash `los20-stock-kernel-lavender-20260406.zip` on device and verify boot
- Phase 02: Apply NetHunter patches (WiFi monitor mode, HID, Bluetooth configs)

## Self-Check: PASSED

All created files verified on disk:
- FOUND: out-los20/arch/arm64/boot/Image.gz-dtb
- FOUND: out-los20/anykernel3-lavender/anykernel.sh
- FOUND: out-los20/los20-stock-kernel-lavender-20260406.zip
- FOUND: out-los20/BUILD_INFO.txt
- FOUND: .planning/phases/01-kernel-foundation/01-02-SUMMARY.md

All commits verified in git log:
- FOUND: 252d980 feat(01-02): Compile stock 4.19.325 kernel with Clang 14 for lavender
- FOUND: b52f7b4 feat(01-02): Package AnyKernel3 flashable ZIP for lavender (4.19.325)
