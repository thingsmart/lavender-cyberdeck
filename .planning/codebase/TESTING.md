# Testing Patterns

**Analysis Date:** 2026-02-08

## Test Framework

**Runner:**
- No formal test framework detected
- Testing is manual verification via build scripts
- Validation happens during build process

**Assertion Library:**
- Bash conditional tests (`[ -f ]`, `[ -d ]`, etc.)
- Command success checks via `$?` and `set -e`

**Run Commands:**
```bash
./build_kernel_phase4.sh              # Docker build with verification
./build_kernel_phase4_macos.sh        # Native macOS build with verification
./build_in_docker_auto.sh             # Quick Docker build (minimal verification)
```

## Test File Organization

**Location:**
- No separate test directory
- Verification embedded in build scripts
- Task Group 4.5 in phase 4 scripts is dedicated verification

**Naming:**
- Verification functions: `verify_build()`, `verify_configuration()`, `check_config()`
- Check functions: `check_docker()`, `check_disk_space()`, `check_ram()`, `check_os()`

**Structure:**
```
build_kernel_phase4.sh
├── prepare_build_environment()
├── compile_kernel_image()
├── compile_kernel_modules()
├── create_anykernel_package()
└── verify_build()               # Verification task group
```

## Test Structure

**Suite Organization:**
```bash
# Task Group 4.5: Build Verification
verify_build() {
    print_header "Task Group 4.5: Build Verification"

    # 4.5.1: Check kernel image size and format
    print_info "[4.5.1] Checking kernel image size and format..."
    # ... verification logic ...

    # 4.5.2: Verify kernel module count
    print_info "[4.5.2] Verifying kernel module count..."
    # ... verification logic ...

    # 4.5.3: Check for WiFi driver modules
    print_info "[4.5.3] Checking for WiFi driver modules..."
    # ... verification logic ...

    # 4.5.4: Verify ZIP package integrity
    print_info "[4.5.4] Verifying ZIP package integrity..."
    # ... verification logic ...

    # 4.5.5: Document build details
    print_info "[4.5.5] Documenting build details..."
    # ... documentation logic ...
}
```

**Patterns:**
- Sequential verification steps numbered per task
- Each step prints status before and after check
- Failures either `exit 1` or print warning and continue

## Verification Types

### Build Artifact Verification

**Kernel Image Checks:**
```bash
# File existence
if [ -f "${KERNEL_SRC}/out/arch/arm64/boot/Image.gz-dtb" ]; then
    print_success "[4.2.2] Kernel image created successfully"
fi

# Size check
IMAGE_SIZE=$(ls -lh "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}" | awk '{print $5}')

# File type check
IMAGE_TYPE=$(file "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}" | cut -d: -f2)
```

**Module Verification:**
```bash
# Count modules
MODULE_COUNT=$(find "${KERNEL_SRC}/out/modules" -name "*.ko" 2>/dev/null | wc -l | xargs)
print_success "Total modules compiled: ${MODULE_COUNT}"

# Find WiFi modules
find out/modules -name "*.ko" | grep -E "rtl|ath|mt76|rt2|8188" > out/wifi_modules_list.txt
WIFI_COUNT=$(wc -l < "${KERNEL_SRC}/out/wifi_modules_list.txt" | xargs)
print_success "WiFi modules found: ${WIFI_COUNT}"
```

**ZIP Package Integrity:**
```bash
# Test ZIP integrity
if unzip -t "${OUTPUT_DIR}/${ZIP_NAME}" > /dev/null 2>&1; then
    print_success "ZIP package integrity verified"
else
    print_error "ZIP package is corrupted!"
    exit 1
fi

# List ZIP contents
unzip -l "${OUTPUT_DIR}/${ZIP_NAME}" | grep -E "Image.gz-dtb|anykernel.sh|modules" | head -5
```

### Kernel Configuration Verification

**Critical Config Options:**
```bash
# From configure-kernel.sh
local required_options=(
    "CONFIG_WIRELESS"
    "CONFIG_CFG80211"
    "CONFIG_MAC80211"
    "CONFIG_BT"
    "CONFIG_USB_CONFIGFS"
    "CONFIG_USB_CONFIGFS_F_HID"
    "CONFIG_PACKET"
)

local missing=()
for option in "${required_options[@]}"; do
    if ! grep -q "^${option}=" .config; then
        missing+=("$option")
    fi
done

if [ ${#missing[@]} -gt 0 ]; then
    print_warning "Missing critical options:"
    for opt in "${missing[@]}"; do
        echo "  - $opt"
    done
fi
```

**WiFi Driver Config:**
```bash
# Check enabled drivers
grep "CONFIG_RTL" .config | grep -E "=m|=y" || echo "  No Realtek drivers found"
grep "CONFIG_RT2" .config | grep -E "=m|=y" || echo "  No Ralink drivers found"
grep "CONFIG_MT76" .config | grep -E "=m|=y" || echo "  No MediaTek drivers found"
```

### Environment Checks

**Docker Availability:**
```bash
check_docker() {
    if ! command -v docker &> /dev/null; then
        print_error "Docker not found. Please install Docker Desktop for macOS."
        exit 1
    fi
    print_success "Docker available: $(docker --version | cut -d' ' -f3 | tr -d ',')"
}
```

**Toolchain Verification:**
```bash
# macOS native
if command -v aarch64-unknown-linux-gnu-gcc &> /dev/null; then
    GCC_VERSION=$(aarch64-unknown-linux-gnu-gcc --version | head -1)
    print_success "Toolchain: ${GCC_VERSION}"
else
    print_error "Cross-compiler not found!"
    exit 1
fi

# Linux/Docker - verified inside container
aarch64-linux-gnu-gcc --version
```

**Disk Space:**
```bash
# From setup-environment.sh
available_space=$(df -BG "${HOME}" | awk 'NR==2 {print $4}' | sed 's/G//')
if [ "$available_space" -lt "$MIN_DISK_SPACE_GB" ]; then
    print_error "Insufficient disk space!"
    # ... offer to continue anyway ...
fi
```

**RAM Check:**
```bash
total_ram=$(free -g | awk '/^Mem:/{print $2}')
if [ "$total_ram" -lt "$MIN_RAM_GB" ]; then
    print_warning "Low RAM detected (${total_ram}GB)"
    print_warning "Build process may be slow."
fi
```

## Post-Build Verification

**Kernel Version Extraction:**
```bash
# Extract from built image
strings out/arch/arm64/boot/Image.gz-dtb | grep "Linux version" | head -1 > out/kernel_version.txt
cat out/kernel_version.txt
```

**Build Info Documentation:**
- Generated in `verify_build()` task 4.5.5
- Location: `${OUTPUT_DIR}/BUILD_INFO_${BUILD_DATE}.txt`
- Contains: kernel version, module counts, WiFi modules list, build environment, installation instructions
- Format: Plain text with box drawing characters for sections

## On-Device Verification

**Not automated in build scripts, but documented:**

```bash
# Verify kernel installed
adb shell uname -r
# Expected: NetHunter kernel version string

# Check modules loaded
adb shell lsmod | grep -E "rtl|ath|rt2"

# List installed modules
adb shell ls /system/lib/modules/

# WiFi adapter detection
adb shell lsusb

# Check driver load
adb shell dmesg | tail -50
```

## Build Time Measurement

**Pattern:**
```bash
START_TIME=$(date +%s)

# ... build operation ...

if [ -f out/arch/arm64/boot/Image.gz-dtb ]; then
    END_TIME=$(date +%s)
    BUILD_TIME=$((END_TIME - START_TIME))
    echo "✓ KERNEL IMAGE COMPILED SUCCESSFULLY!"
    echo "  Build time: ${BUILD_TIME}s"
fi
```

## Error Detection

**Build Failures:**
```bash
# Kernel image
make O=out -j${JOBS} Image.gz-dtb 2>&1 | tee out/kernel_build.log

if [ -f out/arch/arm64/boot/Image.gz-dtb ]; then
    print_success "Kernel image created"
else
    print_error "Kernel image compilation failed!"
    tail -50 out/kernel_build.log  # Show last 50 lines
    exit 1
fi
```

**Module Build Failures:**
```bash
# Non-fatal in some scripts
make -j"$JOBS" modules 2>&1 | tee -a build.log

if [ ${PIPESTATUS[0]} -ne 0 ]; then
    print_warning "Some modules failed to build (this may be OK)"
else
    print_success "Modules built successfully"
fi
```

## Coverage

**Requirements:**
- No code coverage metrics
- Verification covers:
  - ✓ Kernel image exists and is valid gzip
  - ✓ Module count > 0
  - ✓ WiFi modules present
  - ✓ ZIP package integrity
  - ✓ AnyKernel3 structure correct
  - ✗ Kernel boots (requires device)
  - ✗ Modules load (requires device)
  - ✗ WiFi adapters work (requires device + adapter)

**View Verification Output:**
```bash
# During build
./build_kernel_phase4.sh  # Prints verification results inline

# After build
cat out/BUILD_INFO_${BUILD_DATE}.txt
less Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5/out/kernel_build.log
```

## Common Patterns

**Pre-flight Checks:**
```bash
# Always before build
check_docker()           # Docker availability
check_disk_space()       # Sufficient storage
check_ram()              # Sufficient memory
check_os()               # Compatible OS
```

**Post-build Checks:**
```bash
# Always after build
verify_kernel_image()    # Image exists and valid
verify_module_count()    # Modules compiled
verify_wifi_modules()    # WiFi drivers present
verify_zip_integrity()   # Package valid
```

**Conditional Verification:**
```bash
# Only if flag enabled
if [ "$ANYKERNEL" = true ]; then
    verify_zip_package()
fi

if [ "$BUILD_MODULES" = true ]; then
    verify_modules()
fi
```

## Output Validation

**Success Criteria:**

1. **Kernel Image:**
   - File exists at `out/arch/arm64/boot/Image.gz-dtb`
   - Size > 10MB (typical range 15-25MB)
   - File type: `gzip compressed data`

2. **Modules:**
   - Total count > 100 (varies by config)
   - WiFi modules > 0 (NetHunter configs)
   - Modules stripped (smaller size)

3. **Flashable ZIP:**
   - ZIP passes `unzip -t` integrity test
   - Contains `Image.gz-dtb`
   - Contains `anykernel.sh`
   - Contains modules directory (if modules built)
   - Size < 100MB typically

4. **Logs:**
   - Build log exists and contains no fatal errors
   - Kernel version extractable from log or image

## Troubleshooting Patterns

**Build Failure Analysis:**
```bash
# Check last lines of build log
tail -50 out/kernel_build.log

# Search for errors
grep -i "error:" out/kernel_build.log | head -20

# Check warnings
grep -i "warning:" out/kernel_build.log | wc -l
```

**Missing Dependencies:**
```bash
# Docker builds install dependencies automatically
# Native builds check before starting
if ! command -v aarch64-unknown-linux-gnu-gcc &> /dev/null; then
    print_error "Cross-compiler not found!"
    print_warning "Install with: brew install aarch64-unknown-linux-gnu"
    exit 1
fi
```

---

*Testing analysis: 2026-02-08*
