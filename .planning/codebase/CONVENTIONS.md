# Coding Conventions

**Analysis Date:** 2026-02-08

## Naming Patterns

**Files:**
- Shell scripts: `lowercase-with-hyphens.sh` (e.g., `build-kernel.sh`, `setup-environment.sh`)
- Build orchestrators: `action_target_phase.sh` (e.g., `build_kernel_phase4.sh`, `build_kernel_phase4_macos.sh`)
- Docker scripts: `action_in_docker_variant.sh` (e.g., `build_in_docker_auto.sh`)
- Temporary scripts: `/tmp/docker_*_phase*.sh` pattern for Docker-internal build scripts

**Functions:**
- Snake_case with descriptive names: `prepare_build_environment()`, `compile_kernel_image()`, `verify_build()`
- Helper functions: `print_header()`, `print_success()`, `print_error()`, `print_warning()`, `print_info()`
- Check functions: `check_docker()`, `check_disk_space()`, `check_config()`, `check_os()`

**Variables:**
- UPPERCASE for global constants: `PROJECT_DIR`, `KERNEL_SRC`, `OUTPUT_DIR`, `BUILD_DATE`, `BUILD_VERSION`
- UPPERCASE for environment vars: `ARCH`, `SUBARCH`, `CROSS_COMPILE`, `CROSS_COMPILE_ARM32`, `KBUILD_BUILD_USER`
- lowercase for local vars: `found_defconfig`, `backup`, `start_time`, `end_time`
- Toolchain identifiers: prefix `TC_` (e.g., `TC_GCC_ARM64`, `TC_CLANG`, `TC_NDK`)

**Paths:**
- Absolute paths for critical directories: `/Users/<user>/...`
- Relative paths within kernel source: `out/arch/arm64/boot/Image.gz-dtb`
- Docker mount point: `/work` for project root

## Code Style

**Formatting:**
- Indentation: 4 spaces (not tabs)
- Line endings: Unix (LF)
- Shebang: `#!/bin/bash` (explicit bash, not `/bin/sh`)
- Script structure: Header comment block → `set -e` → Color definitions → Configuration → Functions → Main execution

**Linting:**
- No formal linter detected in codebase
- Manual code review appears to be standard
- Shellcheck not enforced but recommended

## Import Organization

**Order:**
1. Color definitions first (for consistent output)
2. Project paths and configuration
3. Build metadata (dates, versions)
4. Helper functions (print, check)
5. Main logic functions (build, compile, verify)
6. Main execution block at end

**Path Aliases:**
- `${PROJECT_DIR}` → project root
- `${KERNEL_SRC}` → kernel source tree
- `${OUTPUT_DIR}` → build outputs
- `${ANYKERNEL_TEMPLATE}` → AnyKernel3 template
- `${BUILD_DIR}` → earlier phase scripts use `${HOME}/nethunter-build`

## Error Handling

**Patterns:**
- Always use `set -e` at script start (exit on error)
- Explicit error checks after critical operations:
  ```bash
  if [ ! -f "${OUTPUT_DIR}/${ZIP_NAME}" ]; then
      print_error "ZIP package creation failed!"
      exit 1
  fi
  ```
- Use `|| true` to allow non-fatal failures:
  ```bash
  rm -rf "${KERNEL_SRC}/out/arch" "${KERNEL_SRC}/out/*.log" 2>/dev/null || true
  ```
- Redirect stderr to /dev/null for expected failures: `2>/dev/null`
- Check command availability before use:
  ```bash
  if ! command -v docker &> /dev/null; then
      print_error "Docker not found. Please install Docker Desktop for macOS."
      exit 1
  fi
  ```

**Docker error handling:**
- Build scripts in Docker containers also use `set -e`
- Docker run commands capture exit codes implicitly
- Post-Docker checks verify expected outputs exist

## Logging

**Framework:** Console output with ANSI color codes

**Color scheme:**
- RED (`\033[0;31m`) - Errors
- GREEN (`\033[0;32m`) - Success messages
- YELLOW (`\033[1;33m`) - Warnings
- BLUE (`\033[0;34m`) - Headers/sections
- CYAN (`\033[0;36m`) - Info messages
- MAGENTA (`\033[0;35m`) - Additional info (used in some scripts)
- NC (`\033[0m`) - Reset/no color

**Patterns:**
- Always use helper functions for output: `print_success()`, `print_error()`, `print_warning()`, `print_info()`
- Headers use box drawing with equals signs:
  ```bash
  echo -e "${BLUE}════════════════════════════════════════════════${NC}"
  echo -e "${BLUE}  $1${NC}"
  echo -e "${BLUE}════════════════════════════════════════════════${NC}"
  ```
- Task numbering in output: `[4.1.1]`, `[4.2.3]` (phase.group.task format)
- Unicode symbols for visual feedback: `✓`, `✗`, `⚠`, `ℹ`, `📦`, `🔧`, `🔨`
- Build logs written to files: `out/kernel_build.log`, `out/modules_build.log`

**Log files:**
- Kernel build: `${KERNEL_SRC}/out/kernel_build.log` (via `tee`)
- Modules build: `${KERNEL_SRC}/out/modules_build.log` (via `tee`)
- Docker output: captured to same logs via `2>&1 | tee`

## Comments

**When to Comment:**
- File headers: Purpose, device, environment, date
  ```bash
  # Phase 4: Kernel Build Script for Kali NetHunter
  # Device: Xiaomi Redmi Note 7 (lavender)
  # Environment: macOS with Docker
  # Date: 2025-11-29
  ```
- Section separators: `# Task Group 4.1: Build Environment Preparation`
- Complex logic: Explain WHY, not WHAT (code should be self-documenting)
- Configuration values: `# Build info`, `# Colors for output`

**JSDoc/TSDoc:**
- Not applicable (bash scripts)
- Function documentation via comments before function:
  ```bash
  # Task Group 4.1: Build Environment Preparation
  prepare_build_environment() {
  ```

## Function Design

**Size:**
- Functions should be focused on single task groups
- Build phase functions: 40-100 lines typical
- Helper functions: 2-10 lines
- Main orchestration: 10-30 lines (delegates to task functions)

**Parameters:**
- Environment variables preferred over function parameters
- Use global variables for shared state (`KERNEL_SRC`, `OUTPUT_DIR`, etc.)
- Command-line parsing in scripts uses `while [[ $# -gt 0 ]]` pattern with `case` statement

**Return Values:**
- Exit codes: 0 for success, 1 for failure
- Functions set global variables as side effects
- Boolean checks via return codes: `if [ "$CLEAN" = false ]; then return; fi`

## Module Design

**Exports:**
- Scripts are standalone executables, not sourced libraries
- Exception: `scripts/kconfig/merge_config.sh` used via dot-sourcing (`. tools/ak3-core.sh`)
- Environment variables exported for child processes (make, docker)

**Barrel Files:**
- Not applicable to bash scripts
- No module system; all scripts are entry points

## Shell Script Specifics

**Quoting:**
- Always quote variables with spaces: `"${PROJECT_DIR}"`
- Unquoted only in arithmetic contexts or known-safe cases
- Heredocs use `'EOF'` to prevent expansion: `<< 'EOFSCRIPT'`

**Environment Variables:**
- Export for child processes: `export ARCH=arm64`
- Set at function level when scope is limited
- Cross-compiler vars follow Android/Linux kernel conventions:
  ```bash
  export CROSS_COMPILE=aarch64-linux-gnu-
  export CROSS_COMPILE_ARM32=arm-linux-gnueabihf-
  ```

**Platform Detection:**
- macOS: Use `sysctl -n hw.ncpu` for CPU count
- Linux: Use `nproc` or `nproc --all`
- Toolchain prefix differs: `aarch64-unknown-linux-gnu-` (macOS Homebrew) vs `aarch64-linux-gnu-` (Linux/Docker)

**Docker Patterns:**
- Create build script in `/tmp` as heredoc
- Mount project dir as `/work` volume
- Use `--rm` flag for cleanup
- Capture Docker exit via implicit shell error handling (`set -e`)
- Install dependencies silently: `-qq` and `> /dev/null 2>&1`

**Date/Time Formatting:**
- Build dates: `$(date +%Y%m%d)` → `20250208`
- Build times: `$(date +%H%M%S)` → `143025`
- Human-readable: `$(date)` → `Sat Feb  8 14:30:25 CET 2026`
- Timing: `START_TIME=$(date +%s)`, then calculate `$((END_TIME - START_TIME))`

## Configuration Management

**Kernel defconfig:**
- Base defconfig: `lavender-perf_defconfig` (standard build) or `lavender-nethunter_defconfig` (NetHunter build)
- Config merging via `scripts/kconfig/merge_config.sh` (when available)
- Config backup before regeneration: `.config.backup-$(date +%Y%m%d-%H%M%S)`

**AnyKernel3 configuration:**
- Generated from heredoc in build script (not separate file)
- Device-specific values: `device.name1=lavender`, `block=/dev/block/bootdevice/by-name/boot`
- Always overwrite template `anykernel.sh` for device compatibility

**Build configuration:**
- Hardcoded paths in phase 4 scripts (not configurable)
- Earlier phase scripts use `${BUILD_DIR}` for flexibility
- No config files; all settings in script variables

---

*Convention analysis: 2026-02-08*
