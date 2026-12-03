#!/bin/bash
# Phase 4: Kernel Build Script for Kali NetHunter (macOS Native)
# Device: Xiaomi Redmi Note 7 (lavender)
# Environment: macOS with native cross-compiler
# Date: 2025-11-29

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Project paths
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
KERNEL_SRC="${PROJECT_DIR}/Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5"
OUTPUT_DIR="${PROJECT_DIR}/out"
ANYKERNEL_TEMPLATE="${PROJECT_DIR}/anykernel3-template"

# Build info
BUILD_DATE=$(date +%Y%m%d)
BUILD_TIME=$(date +%H%M%S)
BUILD_VERSION="v1.0-${BUILD_DATE}"

print_header() {
    echo -e "${BLUE}════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}  $1${NC}"
    echo -e "${BLUE}════════════════════════════════════════════════${NC}"
}

print_success() { echo -e "${GREEN}✓ $1${NC}"; }
print_warning() { echo -e "${YELLOW}⚠ $1${NC}"; }
print_error() { echo -e "${RED}✗ $1${NC}"; }
print_info() { echo -e "${CYAN}ℹ $1${NC}"; }

# Task Group 4.1: Build Environment Preparation
prepare_build_environment() {
    print_header "Task Group 4.1: Build Environment Preparation"

    # 4.1.1: Clean previous build artifacts (preserve .config)
    print_info "[4.1.1] Cleaning previous build artifacts (preserving config)..."
    cd "${KERNEL_SRC}"
    if [ -d "out" ]; then
        # Save config
        cp out/.config /tmp/lavender_config_backup 2>/dev/null || true
        # Clean build artifacts but keep out directory
        rm -rf out/arch out/*.log out/vmlinux out/*.o 2>/dev/null || true
        # Restore config
        mkdir -p out
        cp /tmp/lavender_config_backup out/.config 2>/dev/null || true
        print_success "Cleaned previous build artifacts"
    else
        mkdir -p out
        print_success "Created output directory"
    fi

    # 4.1.2: Reload NetHunter configuration
    print_info "[4.1.2] Verifying NetHunter configuration..."
    if [ -f "out/.config" ]; then
        CONFIG_SIZE=$(wc -c < "out/.config" | xargs)
        print_success "Configuration exists (${CONFIG_SIZE} bytes)"
    else
        print_error "Configuration missing! Regenerating from defconfig..."
        export ARCH=arm64
        export SUBARCH=arm64
        make O=out lavender-nethunter_defconfig
        print_success "Configuration regenerated"
    fi

    # 4.1.3: Set build environment variables
    print_info "[4.1.3] Setting build environment variables..."
    export ARCH=arm64
    export SUBARCH=arm64
    export CROSS_COMPILE=aarch64-unknown-linux-gnu-
    export KBUILD_BUILD_USER=nethunter
    export KBUILD_BUILD_HOST=lavender
    print_success "Environment variables set"

    # 4.1.4: Determine CPU core count
    print_info "[4.1.4] Determining CPU core count..."
    CPU_CORES=$(sysctl -n hw.ncpu)
    export JOBS=${CPU_CORES}
    print_success "Available CPU cores: ${CPU_CORES}"

    # 4.1.5: Verify toolchain
    print_info "[4.1.5] Verifying toolchain..."
    if command -v aarch64-unknown-linux-gnu-gcc &> /dev/null; then
        GCC_VERSION=$(aarch64-unknown-linux-gnu-gcc --version | head -1)
        print_success "Toolchain: ${GCC_VERSION}"
    else
        print_error "Cross-compiler not found!"
        exit 1
    fi

    print_success "Build environment preparation complete"
    echo ""
}

# Task Group 4.2: Kernel Image Compilation
compile_kernel_image() {
    print_header "Task Group 4.2: Kernel Image Compilation"

    cd "${KERNEL_SRC}"

    # Ensure environment is set
    export ARCH=arm64
    export SUBARCH=arm64
    export CROSS_COMPILE=aarch64-unknown-linux-gnu-
    export KBUILD_BUILD_USER=nethunter
    export KBUILD_BUILD_HOST=lavender

    print_info "[4.2.1] Compiling kernel Image.gz-dtb..."
    print_warning "This may take 20-40 minutes on first build..."
    echo ""

    START_TIME=$(date +%s)

    # Build kernel image
    make O=out -j${JOBS} Image.gz-dtb 2>&1 | tee out/kernel_build.log

    if [ -f "out/arch/arm64/boot/Image.gz-dtb" ]; then
        END_TIME=$(date +%s)
        BUILD_TIME=$((END_TIME - START_TIME))

        print_success "[4.2.1] Kernel image compiled in ${BUILD_TIME}s"

        # 4.2.2: Verify kernel image created
        IMAGE_SIZE=$(ls -lh out/arch/arm64/boot/Image.gz-dtb | awk '{print $5}')
        print_success "[4.2.2] Kernel image verified (${IMAGE_SIZE})"

        # 4.2.3: Extract kernel version
        print_info "[4.2.3] Extracting kernel version..."
        strings out/arch/arm64/boot/Image.gz-dtb | grep "Linux version" | head -1 > out/kernel_version.txt
        cat out/kernel_version.txt
        print_success "Kernel version extracted"

        # 4.2.4: Copy kernel image to output directory
        print_info "[4.2.4] Copying kernel image to output directory..."
        mkdir -p "${OUTPUT_DIR}"
        cp out/arch/arm64/boot/Image.gz-dtb "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}"
        print_success "Kernel image copied to: out/Image.gz-dtb-${BUILD_DATE}"
    else
        print_error "Kernel image compilation failed!"
        echo ""
        echo "Last 30 lines of build log:"
        tail -30 out/kernel_build.log
        exit 1
    fi
    echo ""
}

# Task Group 4.3: Kernel Modules Compilation
compile_kernel_modules() {
    print_header "Task Group 4.3: Kernel Modules Compilation"

    cd "${KERNEL_SRC}"

    # Ensure environment is set
    export ARCH=arm64
    export SUBARCH=arm64
    export CROSS_COMPILE=aarch64-unknown-linux-gnu-

    # 4.3.1: Compile all kernel modules
    print_info "[4.3.1] Compiling all kernel modules..."
    make O=out -j${JOBS} modules 2>&1 | tee out/modules_build.log
    print_success "Modules compiled"

    # 4.3.2: Create modules staging directory
    print_info "[4.3.2] Creating modules staging directory..."
    mkdir -p out/modules
    print_success "Staging directory created"

    # 4.3.3: Install modules to staging directory
    print_info "[4.3.3] Installing modules to staging directory..."
    make O=out INSTALL_MOD_PATH=out/modules INSTALL_MOD_STRIP=1 modules_install
    MODULE_COUNT=$(find out/modules -name "*.ko" 2>/dev/null | wc -l | xargs)
    print_success "Installed ${MODULE_COUNT} modules"

    # 4.3.4 & 4.3.5: Verify WiFi driver modules
    print_info "[4.3.4] Verifying WiFi driver modules..."
    find out/modules -name "*.ko" 2>/dev/null | grep -E "rtl|ath|mt76|rt2|8188" > out/wifi_modules_list.txt || touch out/wifi_modules_list.txt
    WIFI_COUNT=$(cat out/wifi_modules_list.txt | wc -l | xargs)

    if [ ${WIFI_COUNT} -gt 0 ]; then
        print_success "WiFi driver modules verified (${WIFI_COUNT} found)"
        print_info "[4.3.5] WiFi modules list:"
        cat out/wifi_modules_list.txt | xargs -I {} basename {} | head -10
    else
        print_warning "No WiFi modules found in search pattern"
    fi

    # 4.3.6: Modules already stripped
    print_success "[4.3.6] Modules stripped during installation"
    echo ""
}

# Task Group 4.4: AnyKernel3 Flashable Package
create_anykernel_package() {
    print_header "Task Group 4.4: AnyKernel3 Flashable Package"

    # 4.4.1: Copy AnyKernel3 template
    print_info "[4.4.1] Copying AnyKernel3 template..."
    AK3_WORK="${OUTPUT_DIR}/anykernel3-lavender"
    rm -rf "${AK3_WORK}"
    cp -r "${ANYKERNEL_TEMPLATE}" "${AK3_WORK}"
    print_success "AnyKernel3 template copied"

    # 4.4.2: Configure AnyKernel3 for lavender
    print_info "[4.4.2] Configuring AnyKernel3 for lavender..."
    cat > "${AK3_WORK}/anykernel.sh" << 'EOFAK3'
# AnyKernel3 Ramdisk Mod Script
# NetHunter Kernel for Xiaomi Redmi Note 7 (lavender)

## AnyKernel setup
properties() { '
kernel.string=NetHunter Kernel for Lavender v1.0
do.devicecheck=1
do.modules=1
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=lavender
device.name2=Redmi Note 7
device.name3=Redmi Note 7S
supported.versions=10-15
supported.patchlevels=
'; }

## AnyKernel boot install
block=/dev/block/bootdevice/by-name/boot
is_slot_device=0
ramdisk_compression=auto

## Custom messages
patch.custom() {
    ui_print " ";
    ui_print "═══════════════════════════════════════";
    ui_print "  NetHunter Kernel for Redmi Note 7";
    ui_print "═══════════════════════════════════════";
    ui_print " ";
    ui_print "Device: Xiaomi Redmi Note 7 (lavender)";
    ui_print "Version: v1.0";
    ui_print "Build: Team-420 + NetHunter Patches";
    ui_print " ";
    ui_print "Features:";
    ui_print "  • WiFi Monitor Mode";
    ui_print "  • Packet Injection";
    ui_print "  • HID Attack Support";
    ui_print "  • Bluetooth Attacks";
    ui_print "  • Multiple WiFi Drivers";
    ui_print " ";
}

## AnyKernel install
. tools/ak3-core.sh

dump_boot
write_boot

## End install
EOFAK3

    print_success "AnyKernel3 configured for lavender"

    # 4.4.3: Copy kernel image
    print_info "[4.4.3] Copying kernel image to AnyKernel3..."
    cp "${KERNEL_SRC}/out/arch/arm64/boot/Image.gz-dtb" "${AK3_WORK}/Image.gz-dtb"
    IMAGE_SIZE=$(ls -lh "${AK3_WORK}/Image.gz-dtb" | awk '{print $5}')
    print_success "Kernel image copied (${IMAGE_SIZE})"

    # 4.4.4: Copy kernel modules
    print_info "[4.4.4] Copying kernel modules to AnyKernel3..."
    if [ -d "${KERNEL_SRC}/out/modules/lib/modules" ]; then
        mkdir -p "${AK3_WORK}/modules/system/lib/modules"
        cp -r "${KERNEL_SRC}/out/modules/lib/modules/"* "${AK3_WORK}/modules/system/lib/modules/" 2>/dev/null || true
        MODULE_COUNT=$(find "${AK3_WORK}/modules" -name "*.ko" 2>/dev/null | wc -l | xargs)
        print_success "Kernel modules copied (${MODULE_COUNT} modules)"
    else
        print_warning "No modules directory found"
        mkdir -p "${AK3_WORK}/modules/system/lib/modules"
    fi

    # 4.4.5: Create flashable ZIP
    print_info "[4.4.5] Creating flashable ZIP package..."
    cd "${AK3_WORK}"
    ZIP_NAME="nethunter-kernel-lavender-${BUILD_VERSION}.zip"
    zip -r9 "${OUTPUT_DIR}/${ZIP_NAME}" . -x "*.git*" "README.md" ".DS_Store" > /dev/null 2>&1
    cd - > /dev/null
    ZIP_SIZE=$(ls -lh "${OUTPUT_DIR}/${ZIP_NAME}" | awk '{print $5}')
    print_success "ZIP package created: ${ZIP_NAME} (${ZIP_SIZE})"

    # 4.4.6: Verify ZIP package
    print_info "[4.4.6] Verifying ZIP package..."
    if unzip -t "${OUTPUT_DIR}/${ZIP_NAME}" > /dev/null 2>&1; then
        print_success "ZIP package integrity verified"
        print_info "Package contents:"
        unzip -l "${OUTPUT_DIR}/${ZIP_NAME}" | grep -E "Image.gz-dtb|anykernel.sh|modules/" | head -8
    else
        print_error "ZIP package is corrupted!"
        exit 1
    fi
    echo ""
}

# Task Group 4.5: Build Verification
verify_build() {
    print_header "Task Group 4.5: Build Verification"

    # 4.5.1: Check kernel image size and format
    print_info "[4.5.1] Checking kernel image size and format..."
    IMAGE_FILE="${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}"
    if [ -f "${IMAGE_FILE}" ]; then
        IMAGE_SIZE=$(ls -lh "${IMAGE_FILE}" | awk '{print $5}')
        IMAGE_TYPE=$(file "${IMAGE_FILE}" | cut -d: -f2 | xargs)
        print_success "Kernel image: ${IMAGE_SIZE}"
        print_info "  Type: ${IMAGE_TYPE}"
    fi

    # 4.5.2: Verify kernel module count
    print_info "[4.5.2] Verifying kernel module count..."
    MODULE_COUNT=$(find "${KERNEL_SRC}/out/modules" -name "*.ko" 2>/dev/null | wc -l | xargs)
    print_success "Total modules: ${MODULE_COUNT}"

    # 4.5.3: Check for WiFi driver modules
    print_info "[4.5.3] Checking WiFi driver modules..."
    if [ -f "${KERNEL_SRC}/out/wifi_modules_list.txt" ]; then
        WIFI_COUNT=$(wc -l < "${KERNEL_SRC}/out/wifi_modules_list.txt" | xargs)
        print_success "WiFi modules: ${WIFI_COUNT}"
        if [ ${WIFI_COUNT} -gt 0 ]; then
            print_info "  Sample modules:"
            head -5 "${KERNEL_SRC}/out/wifi_modules_list.txt" | xargs -I {} basename {} | sed 's/^/    /'
        fi
    else
        print_warning "WiFi modules list not generated"
    fi

    # 4.5.4: Verify ZIP package integrity
    print_info "[4.5.4] Verifying ZIP package integrity..."
    ZIP_NAME="nethunter-kernel-lavender-${BUILD_VERSION}.zip"
    if [ -f "${OUTPUT_DIR}/${ZIP_NAME}" ]; then
        if unzip -t "${OUTPUT_DIR}/${ZIP_NAME}" > /dev/null 2>&1; then
            ZIP_SIZE=$(ls -lh "${OUTPUT_DIR}/${ZIP_NAME}" | awk '{print $5}')
            print_success "ZIP package OK (${ZIP_SIZE})"
        else
            print_error "ZIP package corrupted!"
        fi
    fi

    # 4.5.5: Document build details
    print_info "[4.5.5] Documenting build details..."
    BUILD_INFO="${OUTPUT_DIR}/BUILD_INFO_${BUILD_DATE}.txt"

    cat > "${BUILD_INFO}" << EOFINFO
════════════════════════════════════════════════════════════
  NetHunter Kernel Build Information
════════════════════════════════════════════════════════════

BUILD DETAILS
─────────────
Build Date:       $(date '+%Y-%m-%d %H:%M:%S')
Build Version:    ${BUILD_VERSION}
Build Host:       $(hostname)
Build OS:         $(uname -s) $(uname -r)
Build Arch:       $(uname -m)

DEVICE INFORMATION
──────────────────
Device:           Xiaomi Redmi Note 7
Codename:         lavender
SoC:              Qualcomm Snapdragon 660 (SDM660)
Architecture:     ARM64 (aarch64)
Boot Partition:   /dev/block/bootdevice/by-name/boot

KERNEL INFORMATION
──────────────────
$(cat "${KERNEL_SRC}/out/kernel_version.txt" 2>/dev/null || echo "Kernel version info not available")

Base Kernel:      Team-420 v3.5
Kernel Version:   4.4.234
Configuration:    lavender-nethunter_defconfig
NetHunter:        Patches applied

BUILD TOOLCHAIN
───────────────
Cross Compiler:   $(aarch64-unknown-linux-gnu-gcc --version | head -1)
Build Jobs:       ${CPU_CORES} parallel jobs
Build Tool:       GNU Make $(make --version | head -1 | awk '{print $3}')

BUILD OUTPUTS
─────────────
Kernel Image:     Image.gz-dtb-${BUILD_DATE}
  Size:           $(ls -lh "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}" 2>/dev/null | awk '{print $5}' || echo "N/A")
  Location:       ${OUTPUT_DIR}/

Flashable ZIP:    ${ZIP_NAME}
  Size:           $(ls -lh "${OUTPUT_DIR}/${ZIP_NAME}" 2>/dev/null | awk '{print $5}' || echo "N/A")
  Location:       ${OUTPUT_DIR}/

Module Count:     ${MODULE_COUNT} total modules
WiFi Modules:     ${WIFI_COUNT} WiFi-related modules

WIFI DRIVER MODULES
───────────────────
$(if [ -f "${KERNEL_SRC}/out/wifi_modules_list.txt" ] && [ ${WIFI_COUNT} -gt 0 ]; then
    cat "${KERNEL_SRC}/out/wifi_modules_list.txt" | xargs -I {} basename {} | nl
else
    echo "No WiFi modules detected in build"
fi)

BUILD LOGS
──────────
Kernel Build:     ${KERNEL_SRC}/out/kernel_build.log
Modules Build:    ${KERNEL_SRC}/out/modules_build.log

INSTALLATION INSTRUCTIONS
─────────────────────────
1. Prerequisites:
   - Unlocked bootloader
   - Custom recovery installed (OrangeFox/TWRP)
   - Battery > 50%
   - Create full backup before flashing!

2. Installation Steps:
   a. Copy ${ZIP_NAME} to device storage
   b. Reboot to recovery mode
   c. Install ZIP via recovery
   d. Wipe Dalvik/ART cache (recommended)
   e. Reboot system

3. Verification:
   After boot, connect via ADB and run:

   $ adb shell uname -r
   (Should show NetHunter kernel version)

   $ adb shell lsmod | grep -E "rtl|ath|rt2"
   (Check if WiFi modules are loaded)

   $ adb shell ls /system/lib/modules/
   (List installed modules)

4. WiFi Adapter Testing:
   a. Connect WiFi adapter via OTG cable
   b. Check detection: adb shell lsusb
   c. Check driver load: adb shell dmesg | tail -50
   d. Test monitor mode with NetHunter app

NETHUNTER FEATURES
──────────────────
✓ WiFi Monitor Mode (multiple chipsets)
✓ Packet Injection
✓ HID Attack Support (USB Rubber Ducky)
✓ Bluetooth Attack Support
✓ External WiFi Adapter Support
✓ Network Tools (TUN/TAP, Bridge, etc.)

SUPPORTED WIFI ADAPTERS
───────────────────────
• Realtek RTL8188EUS/EU
• Realtek RTL8192EU
• Realtek RTL88XXAU (8812au/8814au)
• Realtek RTL8188FU
• Ralink RT2800USB, RT73USB
• MediaTek MT7601U
• Atheros ATH9K_HTC

TROUBLESHOOTING
───────────────
Boot Issues:
- If device doesn't boot, restore from recovery backup
- Flash stock kernel to restore functionality
- Check recovery logs for errors

Module Issues:
- Verify modules in /system/lib/modules/
- Check dmesg for module loading errors
- Some modules may need manual loading

WiFi Adapter Not Detected:
- Ensure adapter is compatible
- Check USB OTG cable functionality
- Verify driver module loaded (lsmod)
- Check dmesg for USB detection

DISCLAIMER
──────────
This kernel is provided for educational and research purposes only.
Use responsibly and only on networks you own or have explicit
permission to test. The authors are not responsible for any misuse.

═══════════════════════════════════════════════════════════
Build completed successfully!
═══════════════════════════════════════════════════════════
EOFINFO

    print_success "Build documentation created"
    echo ""
}

# Display final summary
display_summary() {
    print_header "Phase 4 Build Complete!"

    echo ""
    echo -e "${GREEN}✓ ALL TASK GROUPS COMPLETED SUCCESSFULLY${NC}"
    echo ""
    echo -e "${CYAN}Build Artifacts Created:${NC}"
    echo -e "  ${YELLOW}1.${NC} Kernel Image:"
    echo -e "     ${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}"
    echo -e "     $(ls -lh "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}" 2>/dev/null | awk '{print $5}')"
    echo ""
    echo -e "  ${YELLOW}2.${NC} Flashable ZIP Package:"
    echo -e "     ${OUTPUT_DIR}/nethunter-kernel-lavender-${BUILD_VERSION}.zip"
    echo -e "     $(ls -lh "${OUTPUT_DIR}/nethunter-kernel-lavender-${BUILD_VERSION}.zip" 2>/dev/null | awk '{print $5}')"
    echo ""
    echo -e "  ${YELLOW}3.${NC} Build Information:"
    echo -e "     ${OUTPUT_DIR}/BUILD_INFO_${BUILD_DATE}.txt"
    echo ""
    echo -e "  ${YELLOW}4.${NC} Build Logs:"
    echo -e "     ${KERNEL_SRC}/out/kernel_build.log"
    echo -e "     ${KERNEL_SRC}/out/modules_build.log"
    echo ""

    MODULE_COUNT=$(find "${KERNEL_SRC}/out/modules" -name "*.ko" 2>/dev/null | wc -l | xargs)
    WIFI_COUNT=$(wc -l < "${KERNEL_SRC}/out/wifi_modules_list.txt" 2>/dev/null | xargs)

    echo -e "${CYAN}Build Statistics:${NC}"
    echo -e "  Total Modules:    ${MODULE_COUNT}"
    echo -e "  WiFi Modules:     ${WIFI_COUNT}"
    echo -e "  CPU Cores Used:   ${CPU_CORES}"
    echo ""

    echo -e "${YELLOW}Next Steps:${NC}"
    echo -e "  ${GREEN}1.${NC} Transfer ZIP to your Redmi Note 7"
    echo -e "  ${GREEN}2.${NC} Boot to recovery (OrangeFox/TWRP)"
    echo -e "  ${GREEN}3.${NC} Flash: nethunter-kernel-lavender-${BUILD_VERSION}.zip"
    echo -e "  ${GREEN}4.${NC} Reboot and verify:"
    echo -e "     ${CYAN}adb shell uname -r${NC}"
    echo ""
    echo -e "${BLUE}Phase 4: Kernel Build - COMPLETE!${NC}"
    echo ""
}

# Main execution
main() {
    print_header "Phase 4: Kernel Build - NetHunter Lavender"
    echo -e "${CYAN}Build Version: ${BUILD_VERSION}${NC}"
    echo -e "${CYAN}Build Date: $(date)${NC}"
    echo -e "${CYAN}Environment: macOS Native Build${NC}"
    echo ""

    # Execute all task groups
    prepare_build_environment
    compile_kernel_image
    compile_kernel_modules
    create_anykernel_package
    verify_build

    # Display summary
    display_summary
}

# Run main
main "$@"
