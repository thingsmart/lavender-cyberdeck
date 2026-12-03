# Architecture

**Analysis Date:** 2026-02-08

## Pattern Overview

**Overall:** Multi-Stage Kernel Build Pipeline with Platform-Specific Compilation

**Key Characteristics:**
- Three-tier build system: Docker (cross-platform), macOS native, and manual Linux builds
- Configuration-driven kernel patching with NetHunter-specific modifications
- AnyKernel3-based flashable package generation for Android recovery installation
- Phase-based workflow (setup → configure → build → package → verify)

## Layers

**Build Orchestration Layer:**
- Purpose: Top-level build scripts that coordinate the entire kernel compilation and packaging workflow
- Location: `build_kernel_phase4.sh`, `build_kernel_phase4_macos.sh`, `build_in_docker_auto.sh`
- Contains: Shell scripts with task groups, environment setup, and build verification
- Depends on: Docker runtime (Linux build) or Homebrew toolchain (macOS), kernel source tree, AnyKernel3 template
- Used by: Manual invocation or CI/CD pipeline

**Kernel Source Layer:**
- Purpose: Linux kernel source code with device-specific modifications and WiFi drivers
- Location: `Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/`
- Contains: Kernel C source, ARM64 device trees, defconfig files, Makefiles, driver modules
- Depends on: Cross-compiler toolchain (aarch64-linux-gnu or aarch64-unknown-linux-gnu)
- Used by: Build orchestration layer, configuration scripts

**Configuration Layer:**
- Purpose: NetHunter feature enablement, WiFi driver integration, and device-specific kernel config
- Location: `scripts/configure-kernel.sh`, `kali_dev/kali-nethunter-kernel/config`, defconfig files in `arch/arm64/configs/`
- Contains: Shell scripts that merge base lavender config with NetHunter additions, Kconfig patches
- Depends on: Base lavender_defconfig, NetHunter patches from `kali_dev/kali-nethunter-kernel/patches/`
- Used by: Build orchestration before kernel compilation

**Compilation Layer:**
- Purpose: Execute kernel build (Image.gz-dtb) and module compilation (WiFi drivers, kernel modules)
- Location: Runs in kernel source `out/` directory, invoked via `make` with cross-compile flags
- Contains: Build artifacts (Image.gz-dtb, *.ko modules, build logs)
- Depends on: Configuration layer output (.config file), toolchain (gcc/clang)
- Used by: AnyKernel3 packaging layer

**Packaging Layer:**
- Purpose: Bundle kernel image and modules into a recovery-flashable ZIP
- Location: `anykernel3-template/`, output at `out/nethunter-kernel-lavender-*.zip`
- Contains: AnyKernel3 updater-binary, anykernel.sh (device-specific flash script), kernel image, modules tree
- Depends on: Compiled kernel artifacts, AnyKernel3 META-INF structure
- Used by: End-user flashing via OrangeFox/TWRP recovery

**Reference Layer:**
- Purpose: Pre-built NetHunter kernel as reference for module structure and feature set
- Location: `Kernel/Kern_02-24-kernel-nethunter-20201113-lavender-oldcam-ten/`
- Contains: Extracted boot.img, Image.gz-dtb, modules tree, firmware files
- Depends on: Nothing (static reference)
- Used by: Verification and comparison during development

## Data Flow

**Docker Build Flow (build_kernel_phase4.sh):**

1. Host macOS script checks Docker availability
2. Creates inline Docker build script at `/tmp/docker_kernel_build_phase4.sh`
3. Mounts project directory into Ubuntu 22.04 container at `/work`
4. Container installs toolchain: `gcc-aarch64-linux-gnu`, `gcc-arm-linux-gnueabihf`
5. Sets environment: `ARCH=arm64`, `CROSS_COMPILE=aarch64-linux-gnu-`
6. Loads existing `.config` from `out/.config` (Phase 3 output)
7. Compiles kernel: `make O=out -j$(nproc) Image.gz-dtb` → `out/arch/arm64/boot/Image.gz-dtb`
8. Compiles modules: `make O=out modules` → `*.ko` files
9. Installs modules: `make O=out INSTALL_MOD_PATH=out/modules modules_install` → `out/modules/lib/modules/`
10. Host script copies artifacts from `out/` to `${OUTPUT_DIR}/`
11. Configures AnyKernel3: replaces `anykernel.sh` with lavender-specific version
12. Copies Image.gz-dtb and modules into `out/anykernel3-lavender/`
13. Creates ZIP: `zip -r9 nethunter-kernel-lavender-v1.0-*.zip`
14. Verifies ZIP integrity and documents build in `BUILD_INFO_*.txt`

**macOS Native Build Flow (build_kernel_phase4_macos.sh):**

1. Script sets `CROSS_COMPILE=aarch64-unknown-linux-gnu-` (Homebrew toolchain)
2. Verifies toolchain with `aarch64-unknown-linux-gnu-gcc --version`
3. Preserves `.config` from previous phase by backing up to `/tmp/`
4. Compiles kernel directly on macOS: `make O=out -j${JOBS} Image.gz-dtb`
5. Same module build and packaging flow as Docker build
6. Benefits: Faster iteration, no Docker overhead; Limitation: macOS-only

**Configuration to Build Flow:**

1. `scripts/configure-kernel.sh` creates `nethunter_additions.config` fragment
2. Applies base `lavender-nethunter_defconfig` or `lavender-perf_defconfig`
3. Merges NetHunter config: `scripts/kconfig/merge_config.sh .config nethunter_additions.config`
4. Outputs final `.config` to `out/.config`
5. Build scripts consume `.config` without regenerating it

**State Management:**
- Build state persists in `out/` directory (`.config`, compiled objects, modules)
- Build scripts preserve `.config` between runs to avoid re-configuration
- Logs written to `out/kernel_build.log` and `out/modules_build.log`

## Key Abstractions

**Task Group Pattern:**
- Purpose: Organize build process into sequential, verifiable stages
- Examples: `prepare_build_environment()`, `compile_kernel_image()`, `create_anykernel_package()`
- Pattern: Each function group in build_kernel_phase4.sh has numbered sub-tasks (4.1.1, 4.1.2, etc.) with status reporting

**Defconfig Abstraction:**
- Purpose: Device-specific kernel configuration baseline
- Examples: `lavender-nethunter_defconfig`, `lavender-perf_defconfig`
- Pattern: Base defconfig + NetHunter additions merged via `merge_config.sh`

**AnyKernel3 Template:**
- Purpose: Device-agnostic recovery flasher framework, customized per device
- Examples: `anykernel3-template/anykernel.sh` (OnePlus 7 Pro default) → replaced with lavender-specific version
- Pattern: Template defines flash logic (dump_boot, write_boot), device checks, module installation paths

**Module Tree Abstraction:**
- Purpose: Hierarchical module installation matching Android filesystem layout
- Examples: `out/modules/lib/modules/4.4.234-Team420-Nethunter-Lavender-3.5/kernel/drivers/`
- Pattern: Mirrors Android `/system/lib/modules/` structure for seamless install

## Entry Points

**Primary Build Entry:**
- Location: `build_kernel_phase4.sh` (Docker) or `build_kernel_phase4_macos.sh` (macOS native)
- Triggers: Manual execution (`./build_kernel_phase4.sh`)
- Responsibilities: Orchestrate full kernel compilation, module build, AnyKernel3 packaging, verification

**Quick Docker Build:**
- Location: `build_in_docker_auto.sh`
- Triggers: Manual execution for simplified build
- Responsibilities: Uses `lavender-perf_defconfig` instead of NetHunter config, faster iteration

**Configuration Entry:**
- Location: `scripts/configure-kernel.sh`
- Triggers: Manual execution before build (Phase 3 in workflow)
- Responsibilities: Apply NetHunter patches, enable WiFi drivers, create `.config`

**NetHunter Official Builder:**
- Location: `kali_dev/kali-nethunter-kernel/build.sh`
- Triggers: Manual execution (Kali official build system)
- Responsibilities: Clang-based build, patch application, AnyKernel3 packaging with NetHunter-specific structure

## Error Handling

**Strategy:** Defensive shell scripting with early exit and verbose logging

**Patterns:**
- `set -e` at script start: exit immediately on any command failure
- Docker build script embedded with heredoc: captures all errors in container context
- Verification steps after each task group: check file existence, file size, ZIP integrity
- Build log retention: `tee` command writes to both console and log files
- Fallback configurations: if `lavender-nethunter_defconfig` missing, falls back to `lavender-perf_defconfig`
- Config preservation: backs up `.config` before destructive operations

## Cross-Cutting Concerns

**Logging:**
- Build scripts use color-coded output functions: `print_success`, `print_error`, `print_warning`, `print_info`
- Full compilation logs written to `out/kernel_build.log` and `out/modules_build.log`
- Final build summary in `BUILD_INFO_*.txt` with kernel version, module count, flashing instructions

**Validation:**
- Pre-build checks: Docker availability, toolchain verification, `.config` existence
- Post-build verification: kernel image size check, module count, WiFi driver detection, ZIP integrity test
- Configuration verification: `scripts/configure-kernel.sh` checks for critical `CONFIG_*` options

**Toolchain Management:**
- Docker builds use Ubuntu 22.04 packages: `gcc-aarch64-linux-gnu` (ARM64), `gcc-arm-linux-gnueabihf` (ARM32 compat)
- macOS builds use Homebrew: `aarch64-unknown-linux-gnu-gcc`
- NetHunter official builds use Kali-hosted toolchains: Clang 10.0, Google AOSP GCC 4.9
- Environment variables: `CROSS_COMPILE`, `CROSS_COMPILE_ARM32`, `ARCH=arm64`, `SUBARCH=arm64`

---

*Architecture analysis: 2026-02-08*
