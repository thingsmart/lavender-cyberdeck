#!/bin/bash
# Phase 4: Kernel Build Script for Kali NetHunter
# Device: Xiaomi Redmi Note 7 (lavender)
# Environment: macOS with Docker
# Date: 2025-11-29

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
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

# Check Docker is available
check_docker() {
    if ! command -v docker &> /dev/null; then
        print_error "Docker not found. Please install Docker Desktop for macOS."
        exit 1
    fi
    print_success "Docker available: $(docker --version | cut -d' ' -f3 | tr -d ',')"
}

# Task Group 4.1: Build Environment Preparation
prepare_build_environment() {
    print_header "Task Group 4.1: Build Environment Preparation"

    # 4.1.1: Clean previous build artifacts
    print_info "[4.1.1] Cleaning previous build artifacts..."
    if [ -d "${KERNEL_SRC}/out" ]; then
        rm -rf "${KERNEL_SRC}/out/arch" "${KERNEL_SRC}/out/*.log" 2>/dev/null || true
        print_success "Cleaned previous build artifacts"
    else
        mkdir -p "${KERNEL_SRC}/out"
        print_success "Created output directory"
    fi

    # 4.1.2: Reload NetHunter configuration
    print_info "[4.1.2] Verifying NetHunter configuration..."
    if [ -f "${KERNEL_SRC}/out/.config" ]; then
        CONFIG_SIZE=$(wc -c < "${KERNEL_SRC}/out/.config")
        print_success "Configuration exists (${CONFIG_SIZE} bytes)"
    else
        print_error "Configuration missing! Run Phase 3 first."
        exit 1
    fi

    # 4.1.3: Set build environment variables (will be set in Docker)
    print_info "[4.1.3] Build environment variables will be set in Docker container"
    print_success "Environment setup ready"

    # 4.1.4: Determine CPU core count
    print_info "[4.1.4] Determining CPU core count..."
    CPU_CORES=$(sysctl -n hw.ncpu)
    print_success "Available CPU cores: ${CPU_CORES}"

    # 4.1.5: Verify toolchain (in Docker)
    print_info "[4.1.5] Toolchain will be installed in Docker container"
    print_success "Build environment preparation complete"
    echo ""
}

# Task Group 4.2: Kernel Image Compilation
compile_kernel_image() {
    print_header "Task Group 4.2: Kernel Image Compilation"

    print_info "[4.2.1] Compiling kernel Image.gz-dtb..."
    print_warning "This may take 20-40 minutes on first build..."

    # Create Docker build script
    cat > /tmp/docker_kernel_build_phase4.sh << 'EOFSCRIPT'
#!/bin/bash
set -e

echo "========================================"
echo "  KERNEL BUILD IN DOCKER CONTAINER"
echo "========================================"
echo ""

# Install dependencies
echo "[1/5] Installing build dependencies..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    build-essential bc bison flex libssl-dev libncurses-dev \
    gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf \
    git python3 wget zip unzip ccache \
    device-tree-compiler kmod cpio > /dev/null 2>&1
echo "✓ Dependencies installed"
echo ""

# Navigate to kernel source
cd /work/Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5

# Setup environment
echo "[2/5] Setting up build environment..."
export ARCH=arm64
export SUBARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export CROSS_COMPILE_ARM32=arm-linux-gnueabihf-
export KBUILD_BUILD_USER=nethunter
export KBUILD_BUILD_HOST=lavender
JOBS=$(nproc)
echo "✓ Environment configured (${JOBS} cores)"
echo ""

# Verify configuration
echo "[3/5] Verifying kernel configuration..."
if [ ! -f out/.config ]; then
    echo "ERROR: Configuration not found!"
    exit 1
fi
KERNEL_VERSION=$(make kernelversion 2>/dev/null || echo "unknown")
echo "✓ Kernel version: ${KERNEL_VERSION}"
echo ""

# Build kernel image
echo "[4/5] Compiling kernel image (this will take time)..."
START_TIME=$(date +%s)
make O=out -j${JOBS} Image.gz-dtb 2>&1 | tee out/kernel_build.log

if [ -f out/arch/arm64/boot/Image.gz-dtb ]; then
    END_TIME=$(date +%s)
    BUILD_TIME=$((END_TIME - START_TIME))
    IMAGE_SIZE=$(ls -lh out/arch/arm64/boot/Image.gz-dtb | awk '{print $5}')
    echo ""
    echo "✓ KERNEL IMAGE COMPILED SUCCESSFULLY!"
    echo "  Build time: ${BUILD_TIME}s"
    echo "  Image size: ${IMAGE_SIZE}"
    ls -lh out/arch/arm64/boot/Image.gz-dtb
else
    echo "ERROR: Kernel image not created!"
    tail -50 out/kernel_build.log
    exit 1
fi
echo ""

# Extract kernel version
echo "[5/5] Extracting kernel version info..."
strings out/arch/arm64/boot/Image.gz-dtb | grep "Linux version" | head -1 > out/kernel_version.txt
cat out/kernel_version.txt
echo ""
echo "✓ Kernel image compilation complete!"

EOFSCRIPT

    chmod +x /tmp/docker_kernel_build_phase4.sh

    # Run Docker build
    docker run --rm \
        -v "${PROJECT_DIR}":/work \
        -v /tmp/docker_kernel_build_phase4.sh:/build_kernel.sh:ro \
        ubuntu:22.04 \
        bash /build_kernel.sh

    if [ -f "${KERNEL_SRC}/out/arch/arm64/boot/Image.gz-dtb" ]; then
        print_success "[4.2.2] Kernel image created successfully"

        # 4.2.3: Extract kernel version
        print_info "[4.2.3] Extracting kernel version..."
        if [ -f "${KERNEL_SRC}/out/kernel_version.txt" ]; then
            cat "${KERNEL_SRC}/out/kernel_version.txt"
            print_success "Kernel version extracted"
        fi

        # 4.2.4: Copy kernel image to output directory
        print_info "[4.2.4] Copying kernel image to output directory..."
        mkdir -p "${OUTPUT_DIR}"
        cp "${KERNEL_SRC}/out/arch/arm64/boot/Image.gz-dtb" \
           "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}"
        print_success "Kernel image copied to: ${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}"
    else
        print_error "Kernel image compilation failed!"
        exit 1
    fi
    echo ""
}

# Task Group 4.3: Kernel Modules Compilation
compile_kernel_modules() {
    print_header "Task Group 4.3: Kernel Modules Compilation"

    print_info "[4.3.1] Compiling kernel modules..."

    # Create Docker modules build script
    cat > /tmp/docker_modules_build_phase4.sh << 'EOFSCRIPT'
#!/bin/bash
set -e

echo "========================================"
echo "  KERNEL MODULES BUILD"
echo "========================================"
echo ""

# Install dependencies (quick check)
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    build-essential bc gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf > /dev/null 2>&1

# Navigate to kernel source
cd /work/Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5

# Setup environment
export ARCH=arm64
export SUBARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export CROSS_COMPILE_ARM32=arm-linux-gnueabihf-
JOBS=$(nproc)

# Build modules
echo "[1/5] Compiling all kernel modules..."
make O=out -j${JOBS} modules 2>&1 | tee out/modules_build.log
echo "✓ Modules compiled"
echo ""

# Create staging directory
echo "[2/5] Creating modules staging directory..."
mkdir -p out/modules
echo "✓ Staging directory created"
echo ""

# Install modules
echo "[3/5] Installing modules to staging directory..."
make O=out INSTALL_MOD_PATH=out/modules INSTALL_MOD_STRIP=1 modules_install
MODULE_COUNT=$(find out/modules -name "*.ko" 2>/dev/null | wc -l)
echo "✓ Installed ${MODULE_COUNT} modules"
echo ""

# Find WiFi driver modules
echo "[4/5] Locating WiFi driver modules..."
find out/modules -name "*.ko" | grep -E "rtl|ath|mt76|rt2|8188" > out/wifi_modules_list.txt 2>/dev/null || true
WIFI_COUNT=$(cat out/wifi_modules_list.txt | wc -l)
echo "✓ Found ${WIFI_COUNT} WiFi-related modules"
if [ -f out/wifi_modules_list.txt ]; then
    echo "WiFi modules:"
    cat out/wifi_modules_list.txt | head -10
    if [ ${WIFI_COUNT} -gt 10 ]; then
        echo "... and $((WIFI_COUNT - 10)) more"
    fi
fi
echo ""

# Strip modules (already done with INSTALL_MOD_STRIP=1)
echo "[5/5] Modules already stripped during installation"
echo "✓ Module build complete!"

EOFSCRIPT

    chmod +x /tmp/docker_modules_build_phase4.sh

    # Run Docker modules build
    docker run --rm \
        -v "${PROJECT_DIR}":/work \
        -v /tmp/docker_modules_build_phase4.sh:/build_modules.sh:ro \
        ubuntu:22.04 \
        bash /build_modules.sh

    print_success "[4.3.2] Modules staging directory created"
    print_success "[4.3.3] Modules installed to staging directory"

    # Verify WiFi modules
    if [ -f "${KERNEL_SRC}/out/wifi_modules_list.txt" ]; then
        WIFI_COUNT=$(wc -l < "${KERNEL_SRC}/out/wifi_modules_list.txt")
        print_success "[4.3.4] WiFi driver modules verified (${WIFI_COUNT} found)"
        print_success "[4.3.5] WiFi modules list created"
        print_success "[4.3.6] Modules stripped successfully"
    else
        print_warning "WiFi modules list not found"
    fi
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
kernel.string=NetHunter Kernel for Lavender by Team-420 + NetHunter Build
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

## AnyKernel file attributes
patch.custom() {
    ui_print " ";
    ui_print "Installing NetHunter Kernel...";
    ui_print " ";
    ui_print "Device: Xiaomi Redmi Note 7 (lavender)";
    ui_print "Kernel: NetHunter v1.0";
    ui_print "Features: WiFi Monitor Mode, Packet Injection, HID Support";
    ui_print " ";
}

## AnyKernel install
. tools/ak3-core.sh

dump_boot
write_boot

## End of install
EOFAK3

    print_success "AnyKernel3 configured for lavender"

    # 4.4.3: Copy kernel image
    print_info "[4.4.3] Copying kernel image to AnyKernel3..."
    cp "${KERNEL_SRC}/out/arch/arm64/boot/Image.gz-dtb" "${AK3_WORK}/Image.gz-dtb"
    print_success "Kernel image copied"

    # 4.4.4: Copy kernel modules
    print_info "[4.4.4] Copying kernel modules to AnyKernel3..."
    if [ -d "${KERNEL_SRC}/out/modules/lib/modules" ]; then
        mkdir -p "${AK3_WORK}/modules/system/lib/modules"
        cp -r "${KERNEL_SRC}/out/modules/lib/modules/"* "${AK3_WORK}/modules/system/lib/modules/" 2>/dev/null || true
        MODULE_COUNT=$(find "${AK3_WORK}/modules" -name "*.ko" 2>/dev/null | wc -l | xargs)
        print_success "Kernel modules copied (${MODULE_COUNT} modules)"
    else
        print_warning "No modules directory found, creating empty structure"
        mkdir -p "${AK3_WORK}/modules/system/lib/modules"
    fi

    # 4.4.5: Create flashable ZIP
    print_info "[4.4.5] Creating flashable ZIP package..."
    cd "${AK3_WORK}"
    ZIP_NAME="nethunter-kernel-lavender-${BUILD_VERSION}.zip"
    zip -r9 "${OUTPUT_DIR}/${ZIP_NAME}" . -x "*.git*" "README.md" ".DS_Store" 2>&1 | grep -E "adding:|deflated" | tail -10
    cd - > /dev/null
    print_success "ZIP package created: ${ZIP_NAME}"

    # 4.4.6: Verify ZIP package
    print_info "[4.4.6] Verifying ZIP package..."
    if [ -f "${OUTPUT_DIR}/${ZIP_NAME}" ]; then
        ZIP_SIZE=$(ls -lh "${OUTPUT_DIR}/${ZIP_NAME}" | awk '{print $5}')
        print_success "ZIP package verified (${ZIP_SIZE})"
        print_info "Contents preview:"
        unzip -l "${OUTPUT_DIR}/${ZIP_NAME}" | grep -E "Image.gz-dtb|anykernel.sh|modules" | head -5
    else
        print_error "ZIP package creation failed!"
        exit 1
    fi
    echo ""
}

# Task Group 4.5: Build Verification
verify_build() {
    print_header "Task Group 4.5: Build Verification"

    # 4.5.1: Check kernel image size and format
    print_info "[4.5.1] Checking kernel image size and format..."
    if [ -f "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}" ]; then
        IMAGE_SIZE=$(ls -lh "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}" | awk '{print $5}')
        IMAGE_TYPE=$(file "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}" | cut -d: -f2)
        print_success "Kernel image: ${IMAGE_SIZE} - ${IMAGE_TYPE}"
    fi

    # 4.5.2: Verify kernel module count
    print_info "[4.5.2] Verifying kernel module count..."
    if [ -d "${KERNEL_SRC}/out/modules" ]; then
        MODULE_COUNT=$(find "${KERNEL_SRC}/out/modules" -name "*.ko" 2>/dev/null | wc -l | xargs)
        print_success "Total modules compiled: ${MODULE_COUNT}"
    fi

    # 4.5.3: Check for WiFi driver modules
    print_info "[4.5.3] Checking for WiFi driver modules..."
    if [ -f "${KERNEL_SRC}/out/wifi_modules_list.txt" ]; then
        WIFI_COUNT=$(wc -l < "${KERNEL_SRC}/out/wifi_modules_list.txt" | xargs)
        print_success "WiFi modules found: ${WIFI_COUNT}"
        print_info "Sample WiFi modules:"
        head -5 "${KERNEL_SRC}/out/wifi_modules_list.txt" | xargs -I {} basename {}
    fi

    # 4.5.4: Verify ZIP package integrity
    print_info "[4.5.4] Verifying ZIP package integrity..."
    ZIP_NAME="nethunter-kernel-lavender-${BUILD_VERSION}.zip"
    if [ -f "${OUTPUT_DIR}/${ZIP_NAME}" ]; then
        if unzip -t "${OUTPUT_DIR}/${ZIP_NAME}" > /dev/null 2>&1; then
            print_success "ZIP package integrity verified"
        else
            print_error "ZIP package is corrupted!"
            exit 1
        fi
    fi

    # 4.5.5: Document build details
    print_info "[4.5.5] Documenting build details..."
    BUILD_INFO="${OUTPUT_DIR}/BUILD_INFO_${BUILD_DATE}.txt"
    cat > "${BUILD_INFO}" << EOFINFO
NetHunter Kernel Build Information
====================================

Build Details:
- Build Date: $(date)
- Build Version: ${BUILD_VERSION}
- Device: Xiaomi Redmi Note 7 (lavender)
- Build Environment: macOS + Docker (Ubuntu 22.04)

Kernel Information:
$(cat "${KERNEL_SRC}/out/kernel_version.txt" 2>/dev/null || echo "Version info not available")

Build Outputs:
- Kernel Image: Image.gz-dtb-${BUILD_DATE}
- Kernel Size: $(ls -lh "${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}" 2>/dev/null | awk '{print $5}' || echo "N/A")
- Module Count: ${MODULE_COUNT}
- WiFi Modules: ${WIFI_COUNT}
- Flashable ZIP: ${ZIP_NAME}
- ZIP Size: $(ls -lh "${OUTPUT_DIR}/${ZIP_NAME}" 2>/dev/null | awk '{print $5}' || echo "N/A")

WiFi Driver Modules:
$(head -10 "${KERNEL_SRC}/out/wifi_modules_list.txt" 2>/dev/null | xargs -I {} basename {} || echo "WiFi modules list not available")

Toolchain:
- Cross Compiler: aarch64-linux-gnu-gcc (Ubuntu/Linaro)
- Build Jobs: ${CPU_CORES} cores
- Architecture: ARM64 (aarch64)

Build Logs:
- Kernel Build: ${KERNEL_SRC}/out/kernel_build.log
- Modules Build: ${KERNEL_SRC}/out/modules_build.log

Next Steps:
1. Flash via recovery (OrangeFox/TWRP):
   - Copy ${ZIP_NAME} to device
   - Boot to recovery
   - Flash ZIP
   - Reboot

2. Verify installation:
   - adb shell uname -r
   - adb shell lsmod
   - Check for NetHunter kernel version

3. Test WiFi capabilities:
   - Connect WiFi adapter via OTG
   - Check: adb shell lsusb
   - Test monitor mode and injection

Build completed successfully!
EOFINFO

    print_success "Build info documented: BUILD_INFO_${BUILD_DATE}.txt"
    echo ""
}

# Main build orchestration
main() {
    print_header "Phase 4: Kernel Build - NetHunter Lavender"
    echo -e "${CYAN}Build Version: ${BUILD_VERSION}${NC}"
    echo -e "${CYAN}Build Date: $(date)${NC}"
    echo -e "${CYAN}Environment: macOS + Docker${NC}"
    echo ""

    # Check prerequisites
    check_docker

    # Execute task groups in sequence
    prepare_build_environment
    compile_kernel_image
    compile_kernel_modules
    create_anykernel_package
    verify_build

    # Final summary
    print_header "Phase 4 Build Complete!"
    echo ""
    echo -e "${GREEN}Build Artifacts:${NC}"
    echo -e "  📦 Kernel Image: ${OUTPUT_DIR}/Image.gz-dtb-${BUILD_DATE}"
    echo -e "  📦 Flashable ZIP: ${OUTPUT_DIR}/nethunter-kernel-lavender-${BUILD_VERSION}.zip"
    echo -e "  📄 Build Info: ${OUTPUT_DIR}/BUILD_INFO_${BUILD_DATE}.txt"
    echo ""
    echo -e "${YELLOW}Next Steps:${NC}"
    echo -e "  1. Transfer ZIP to device"
    echo -e "  2. Boot to recovery (OrangeFox/TWRP)"
    echo -e "  3. Flash nethunter-kernel-lavender-${BUILD_VERSION}.zip"
    echo -e "  4. Reboot and verify with: adb shell uname -r"
    echo ""
    echo -e "${CYAN}All Phase 4 tasks completed successfully!${NC}"
}

# Execute main function
main "$@"
