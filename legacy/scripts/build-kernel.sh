#!/bin/bash
# Build Kernel for Kali NetHunter
# Redmi Note 7 (lavender)
# Author: NetHunter Build Team
# Date: 2025-10-17

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# Configuration
BUILD_DIR="${HOME}/nethunter-build"
KERNEL_DIR=""
OUTPUT_DIR="${BUILD_DIR}/out/kernel"
TOOLCHAIN=""
JOBS=$(nproc --all)

# Toolchain options
TC_GCC_ARM64="gcc-aarch64"
TC_GCC_SYSTEM="gcc-system"
TC_CLANG="clang"
TC_NDK="ndk"
TC_PROTON="proton-clang"

print_header() {
    echo -e "${BLUE}================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================================${NC}"
}

print_success() { echo -e "${GREEN}✓ $1${NC}"; }
print_warning() { echo -e "${YELLOW}⚠ $1${NC}"; }
print_error() { echo -e "${RED}✗ $1${NC}"; }
print_info() { echo -e "${MAGENTA}ℹ $1${NC}"; }

usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Build kernel with NetHunter support for Redmi Note 7

OPTIONS:
    --kernel-dir DIR        Path to kernel source directory
    --toolchain TYPE        Toolchain to use:
                              gcc-aarch64 (system gcc, default)
                              gcc-system (alias for gcc-aarch64)
                              clang (system clang)
                              ndk (Android NDK)
                              proton-clang (Proton Clang)
    -j, --jobs NUMBER       Number of parallel jobs (default: CPU cores)
    --clean                 Clean before build
    --menuconfig            Run menuconfig before build
    --anykernel             Create AnyKernel3 flashable ZIP
    --modules               Build kernel modules
    -o, --output DIR        Output directory (default: ~/nethunter-build/out/kernel)
    -h, --help              Show this help

EXAMPLES:
    # Build with system GCC
    $0

    # Build with Clang and create flashable ZIP
    $0 --toolchain clang --anykernel

    # Clean build with menuconfig
    $0 --clean --menuconfig

    # Build with 8 parallel jobs
    $0 -j 8

EOF
    exit 1
}

# Parse arguments
CLEAN=false
MENUCONFIG=false
ANYKERNEL=false
BUILD_MODULES=true

while [[ $# -gt 0 ]]; do
    case $1 in
        --kernel-dir)
            KERNEL_DIR="$2"
            shift 2
            ;;
        --toolchain)
            TOOLCHAIN="$2"
            shift 2
            ;;
        -j|--jobs)
            JOBS="$2"
            shift 2
            ;;
        --clean)
            CLEAN=true
            shift
            ;;
        --menuconfig)
            MENUCONFIG=true
            shift
            ;;
        --anykernel)
            ANYKERNEL=true
            shift
            ;;
        --modules)
            BUILD_MODULES=true
            shift
            ;;
        -o|--output)
            OUTPUT_DIR="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            print_error "Unknown option: $1"
            usage
            ;;
    esac
done

detect_kernel_dir() {
    if [ -n "$KERNEL_DIR" ]; then
        return
    fi

    print_header "Detecting Kernel Directory"

    local kernel_dirs=(
        "${BUILD_DIR}/kernels/android_kernel_xiaomi_sdm660_4.19"
        "${BUILD_DIR}/kernels/android_kernel_xiaomi_lavender_4.9"
        "${BUILD_DIR}/kernels/android_kernel_xiaomi_lavender"
        "$(pwd)"
    )

    for dir in "${kernel_dirs[@]}"; do
        if [ -d "$dir" ] && [ -f "$dir/Makefile" ]; then
            KERNEL_DIR="$dir"
            print_success "Found kernel at: $KERNEL_DIR"
            return
        fi
    done

    print_error "No kernel directory found"
    exit 1
}

setup_toolchain() {
    print_header "Setting up Toolchain"

    export ARCH=arm64
    export SUBARCH=arm64
    export HEADER_ARCH=arm64

    # Default to gcc-aarch64 if not specified
    if [ -z "$TOOLCHAIN" ]; then
        TOOLCHAIN="$TC_GCC_ARM64"
    fi

    case "$TOOLCHAIN" in
        "$TC_GCC_ARM64"|"$TC_GCC_SYSTEM")
            if ! command -v aarch64-linux-gnu-gcc &> /dev/null; then
                print_error "aarch64-linux-gnu-gcc not found"
                print_warning "Install with: sudo apt install gcc-aarch64-linux-gnu"
                exit 1
            fi

            export CROSS_COMPILE=aarch64-linux-gnu-
            export CC=aarch64-linux-gnu-gcc

            print_success "Using system GCC toolchain"
            aarch64-linux-gnu-gcc --version | head -1
            ;;

        "$TC_CLANG")
            if ! command -v clang &> /dev/null; then
                print_error "clang not found"
                print_warning "Install with: sudo apt install clang llvm lld"
                exit 1
            fi

            export CROSS_COMPILE=aarch64-linux-gnu-
            export CC=clang
            export CLANG_TRIPLE=aarch64-linux-gnu-
            export LD=ld.lld
            export AR=llvm-ar
            export NM=llvm-nm
            export OBJCOPY=llvm-objcopy
            export OBJDUMP=llvm-objdump
            export STRIP=llvm-strip

            print_success "Using system Clang toolchain"
            clang --version | head -1
            ;;

        "$TC_NDK")
            local ndk_dir="${BUILD_DIR}/toolchains/android-ndk-r27"

            if [ ! -d "$ndk_dir" ]; then
                print_error "Android NDK not found at: $ndk_dir"
                print_warning "Run sync-sources.sh to download toolchains"
                exit 1
            fi

            local ndk_bin="${ndk_dir}/toolchains/llvm/prebuilt/linux-x86_64/bin"

            export CROSS_COMPILE="${ndk_bin}/aarch64-linux-android-"
            export CC="${ndk_bin}/clang"
            export CLANG_TRIPLE=aarch64-linux-gnu-

            print_success "Using Android NDK toolchain"
            "${ndk_bin}/clang" --version | head -1
            ;;

        "$TC_PROTON")
            local proton_dir="${BUILD_DIR}/toolchains/proton-clang"

            if [ ! -d "$proton_dir" ]; then
                print_error "Proton Clang not found at: $proton_dir"
                print_warning "Run sync-sources.sh to download toolchains"
                exit 1
            fi

            export PATH="${proton_dir}/bin:${PATH}"
            export CROSS_COMPILE=aarch64-linux-gnu-
            export CC=clang
            export CLANG_TRIPLE=aarch64-linux-gnu-

            print_success "Using Proton Clang toolchain"
            "${proton_dir}/bin/clang" --version | head -1
            ;;

        *)
            print_error "Unknown toolchain: $TOOLCHAIN"
            exit 1
            ;;
    esac
}

check_config() {
    print_header "Checking Kernel Configuration"

    if [ ! -f ".config" ]; then
        print_error "No .config found"
        print_warning "Run configure-kernel.sh first"
        exit 1
    fi

    print_success "Kernel configuration found"

    # Show some key configs
    echo
    echo "Key NetHunter configurations:"
    grep -E "CONFIG_(WIRELESS|CFG80211|MAC80211|BT|USB_CONFIGFS|RTL|RT2)" .config | grep -E "=y|=m" | head -10
    echo "..."
}

clean_build() {
    if [ "$CLEAN" = false ]; then
        return
    fi

    print_header "Cleaning Build Directory"

    make clean
    make mrproper

    # Restore config
    make lavender_defconfig
    ./scripts/kconfig/merge_config.sh .config nethunter_additions.config 2>/dev/null || true

    print_success "Clean completed"
}

run_menuconfig() {
    if [ "$MENUCONFIG" = false ]; then
        return
    fi

    print_header "Running menuconfig"

    make menuconfig

    print_success "Configuration updated"
}

build_kernel() {
    print_header "Building Kernel"

    echo "Jobs: $JOBS"
    echo "Toolchain: $TOOLCHAIN"
    echo "Output: $OUTPUT_DIR"
    echo

    local start_time=$(date +%s)

    print_info "Building kernel image..."

    # Build kernel image
    make -j"$JOBS" Image.gz-dtb 2>&1 | tee build.log

    if [ ${PIPESTATUS[0]} -ne 0 ]; then
        print_error "Kernel build failed"
        print_warning "Check build.log for details"
        exit 1
    fi

    print_success "Kernel image built successfully"

    # Check if output exists
    if [ ! -f "arch/arm64/boot/Image.gz-dtb" ]; then
        print_error "Image.gz-dtb not found after build"
        exit 1
    fi

    local end_time=$(date +%s)
    local build_time=$((end_time - start_time))

    print_success "Build completed in ${build_time}s"
}

build_modules() {
    if [ "$BUILD_MODULES" = false ]; then
        return
    fi

    print_header "Building Kernel Modules"

    make -j"$JOBS" modules 2>&1 | tee -a build.log

    if [ ${PIPESTATUS[0]} -ne 0 ]; then
        print_warning "Some modules failed to build (this may be OK)"
    else
        print_success "Modules built successfully"
    fi

    # Install modules
    print_info "Installing modules..."
    make INSTALL_MOD_PATH=./modules_out INSTALL_MOD_STRIP=1 modules_install

    print_success "Modules installed to: ./modules_out"
}

copy_output() {
    print_header "Copying Output Files"

    mkdir -p "$OUTPUT_DIR"

    local kernel_version=$(make kernelversion)
    local output_name="Image.gz-dtb-nethunter-lavender-${kernel_version}-$(date +%Y%m%d)"

    # Copy kernel
    cp arch/arm64/boot/Image.gz-dtb "${OUTPUT_DIR}/${output_name}"
    print_success "Kernel copied: ${output_name}"

    # Copy modules if built
    if [ "$BUILD_MODULES" = true ] && [ -d "modules_out" ]; then
        local modules_tar="${OUTPUT_DIR}/modules-nethunter-lavender-${kernel_version}-$(date +%Y%m%d).tar.gz"
        tar czf "$modules_tar" -C modules_out .
        print_success "Modules archived: $(basename $modules_tar)"
    fi

    # Copy config
    cp .config "${OUTPUT_DIR}/config-nethunter-lavender-${kernel_version}"
    print_success "Config copied"

    # Save build info
    cat > "${OUTPUT_DIR}/build-info.txt" << EOF
Kernel Version: $kernel_version
Build Date: $(date)
Toolchain: $TOOLCHAIN
Jobs: $JOBS
Host: $(uname -a)
Compiler: $(${CC} --version | head -1)
EOF

    print_success "Build info saved"
}

create_anykernel_zip() {
    if [ "$ANYKERNEL" = false ]; then
        return
    fi

    print_header "Creating AnyKernel3 Flashable ZIP"

    local ak3_dir="${BUILD_DIR}/anykernel3"

    # Clone AnyKernel3 if not exists
    if [ ! -d "$ak3_dir" ]; then
        print_info "Cloning AnyKernel3..."
        git clone --depth=1 https://github.com/osm0sis/AnyKernel3.git "$ak3_dir"
    fi

    # Create working copy
    local work_dir="${OUTPUT_DIR}/anykernel3-work"
    rm -rf "$work_dir"
    cp -r "$ak3_dir" "$work_dir"

    cd "$work_dir"

    # Configure anykernel.sh
    cat > anykernel.sh << 'AKEOF'
# AnyKernel3 Ramdisk Mod Script
properties() { '
kernel.string=NetHunter Kernel for Lavender by NetHunter Build Team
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

block=/dev/block/bootdevice/by-name/boot
is_slot_device=0
ramdisk_compression=auto

. tools/ak3-core.sh

dump_boot
write_boot
AKEOF

    # Copy kernel
    cp "${KERNEL_DIR}/arch/arm64/boot/Image.gz-dtb" ./

    # Copy modules if available
    if [ -d "${KERNEL_DIR}/modules_out/lib/modules" ]; then
        mkdir -p modules/system/lib/modules
        cp -r "${KERNEL_DIR}/modules_out/lib/modules/"* modules/system/lib/modules/
        print_success "Modules included in ZIP"
    fi

    # Create ZIP
    local kernel_version=$(cd "$KERNEL_DIR" && make kernelversion)
    local zip_name="nethunter-kernel-lavender-${kernel_version}-$(date +%Y%m%d).zip"

    zip -r9 "${OUTPUT_DIR}/${zip_name}" * -x .git README.md .gitignore

    cd - > /dev/null

    # Cleanup
    rm -rf "$work_dir"

    print_success "Flashable ZIP created: ${zip_name}"
    print_info "Flash via recovery: TWRP, OrangeFox, etc."
}

show_summary() {
    print_header "Build Summary"

    echo
    echo "Kernel directory: ${YELLOW}${KERNEL_DIR}${NC}"
    echo "Output directory: ${YELLOW}${OUTPUT_DIR}${NC}"
    echo

    echo "Output files:"
    ls -lh "$OUTPUT_DIR" | tail -n +2 | awk '{print "  " $9 " (" $5 ")"}'

    echo
    print_success "Kernel build completed successfully!"

    if [ "$ANYKERNEL" = true ]; then
        echo
        echo "To flash the kernel:"
        echo "1. Reboot to recovery (OrangeFox/TWRP)"
        echo "2. Flash the ZIP file"
        echo "3. Reboot system"
    else
        echo
        echo "To create flashable ZIP:"
        echo "  ${YELLOW}$0 --anykernel${NC}"
    fi

    echo
    echo "Next steps:"
    echo "- Test kernel with: ${YELLOW}adb shell uname -a${NC}"
    echo "- Check modules: ${YELLOW}adb shell lsmod${NC}"
    echo "- Install NetHunter app and chroot"
}

# Main execution
main() {
    print_header "NetHunter Kernel Build"

    detect_kernel_dir
    cd "$KERNEL_DIR"

    echo "Kernel: $KERNEL_DIR"
    echo "Toolchain: ${TOOLCHAIN:-auto-detect}"
    echo "Jobs: $JOBS"
    echo

    setup_toolchain
    check_config
    clean_build
    run_menuconfig
    build_kernel
    build_modules
    copy_output
    create_anykernel_zip

    show_summary
}

main "$@"
