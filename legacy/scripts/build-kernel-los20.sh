#!/bin/bash
# LineageOS 20 Kernel Build Script for Lavender
# Kernel: Linux 4.19.x with Clang 14 toolchain
# Device: Xiaomi Redmi Note 7 (lavender)
# Environment: macOS with Docker (Ubuntu 22.04)
# Date: 2026-02-08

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
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"
KERNEL_SRC="${PROJECT_DIR}/Kernel/kernel-lavender-4.19"
OUTPUT_DIR="${PROJECT_DIR}/out-los20"
DOCKER_DIR="${PROJECT_DIR}/docker"

# Build configuration
DEFCONFIG="lavender_defconfig"
JOBS=$(sysctl -n hw.ncpu 2>/dev/null || echo 4)
BUILD_DATE=$(date +%Y%m%d)
BUILD_TIME_START=$(date +%s)

# Parse arguments
CLEAN_BUILD=0
CUSTOM_DEFCONFIG=""
CUSTOM_JOBS=""

print_header() {
    echo -e "${BLUE}════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}  $1${NC}"
    echo -e "${BLUE}════════════════════════════════════════════════${NC}"
}

print_success() { echo -e "${GREEN}✓ $1${NC}"; }
print_warning() { echo -e "${YELLOW}⚠ $1${NC}"; }
print_error() { echo -e "${RED}✗ $1${NC}"; }
print_info() { echo -e "${CYAN}ℹ $1${NC}"; }

usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  --clean              Clean build output before starting"
    echo "  --defconfig=NAME     Use custom defconfig (default: lavender_defconfig)"
    echo "  --jobs=N             Number of parallel build jobs (default: CPU cores)"
    echo "  -h, --help           Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0                   # Normal build"
    echo "  $0 --clean           # Clean build"
    echo "  $0 --jobs=8          # Use 8 parallel jobs"
}

# Parse command line arguments
for arg in "$@"; do
    case $arg in
        --clean)
            CLEAN_BUILD=1
            shift
            ;;
        --defconfig=*)
            CUSTOM_DEFCONFIG="${arg#*=}"
            shift
            ;;
        --jobs=*)
            CUSTOM_JOBS="${arg#*=}"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            print_error "Unknown option: $arg"
            usage
            exit 1
            ;;
    esac
done

# Apply custom settings
[ -n "$CUSTOM_DEFCONFIG" ] && DEFCONFIG="$CUSTOM_DEFCONFIG"
[ -n "$CUSTOM_JOBS" ] && JOBS="$CUSTOM_JOBS"

# Check prerequisites
check_prerequisites() {
    print_header "Checking Prerequisites"

    # Check Docker
    if ! command -v docker &> /dev/null; then
        print_error "Docker not found. Please install Docker Desktop for macOS."
        exit 1
    fi
    print_success "Docker available: $(docker --version | cut -d' ' -f3 | tr -d ',')"

    # Check kernel source
    if [ ! -d "$KERNEL_SRC" ]; then
        print_error "Kernel source not found at: $KERNEL_SRC"
        exit 1
    fi
    print_success "Kernel source found"

    # Check defconfig
    if [ ! -f "$KERNEL_SRC/arch/arm64/configs/$DEFCONFIG" ]; then
        print_error "Defconfig not found: $DEFCONFIG"
        exit 1
    fi
    print_success "Defconfig: $DEFCONFIG"

    echo ""
}

# Build Docker image
build_docker_image() {
    print_header "Task Group 2.1: Docker Build Environment"

    print_info "[2.1.1] Building Docker image with Clang 14 toolchain..."

    if docker build -t nethunter-clang14 -f "${DOCKER_DIR}/Dockerfile.clang14" "${DOCKER_DIR}"; then
        print_success "Docker image built successfully"
    else
        print_error "Docker image build failed"
        exit 1
    fi

    print_info "[2.1.2] Verifying Docker image..."
    docker run --rm nethunter-clang14 clang-14 --version | head -1
    print_success "Docker image verified"

    echo ""
}

# Prepare build environment
prepare_build() {
    print_header "Task Group 2.2: Build Preparation"

    if [ $CLEAN_BUILD -eq 1 ]; then
        print_info "[2.2.1] Cleaning previous build artifacts..."
        rm -rf "$OUTPUT_DIR"
        print_success "Build output cleaned"
    fi

    print_info "[2.2.2] Creating output directory..."
    mkdir -p "$OUTPUT_DIR"
    print_success "Output directory: $OUTPUT_DIR"

    print_info "[2.2.3] Build configuration:"
    echo "  - Kernel source: $KERNEL_SRC"
    echo "  - Defconfig: $DEFCONFIG"
    echo "  - Build jobs: $JOBS"
    echo "  - Output: $OUTPUT_DIR"
    print_success "Build preparation complete"

    echo ""
}

# Build kernel
build_kernel() {
    print_header "Task Group 2.3: Kernel Compilation"

    print_info "[2.3.1] Compiling kernel with Clang 14..."
    print_warning "This may take 20-40 minutes on first build..."

    # Create Docker build script
    cat > /tmp/docker_kernel_build_los20.sh << 'EOFSCRIPT'
#!/bin/bash
set -e

echo "========================================"
echo "  KERNEL BUILD - LineageOS 20"
echo "  Kernel: Linux 4.19.x"
echo "  Toolchain: Clang 14"
echo "========================================"
echo ""

# Navigate to kernel source
cd /work/kernel-source

# Setup environment
export ARCH=arm64
export SUBARCH=arm64
export CLANG_TRIPLE=aarch64-linux-gnu-
export CROSS_COMPILE=aarch64-linux-gnu-
export CROSS_COMPILE_ARM32=arm-linux-gnueabihf-
export KBUILD_BUILD_USER=nethunter
export KBUILD_BUILD_HOST=lavender
JOBS=$(nproc)

echo "[1/6] Setting up build environment..."
echo "  - Architecture: arm64"
echo "  - Toolchain: Clang 14 + LLVM"
echo "  - Jobs: ${JOBS}"
echo ""

# Configure kernel
echo "[2/6] Configuring kernel with $DEFCONFIG..."
make O=/work/out HOSTCC=clang-14 $DEFCONFIG
if [ $? -eq 0 ]; then
    echo "✓ Kernel configured successfully"
else
    echo "✗ Kernel configuration failed"
    exit 1
fi
echo ""

# Extract kernel version
KERNEL_VERSION=$(make kernelversion 2>/dev/null || echo "unknown")
echo "[3/6] Kernel version: ${KERNEL_VERSION}"
echo ""

# Build kernel image
echo "[4/6] Compiling kernel image (Image.gz-dtb)..."
BUILD_START=$(date +%s)

make O=/work/out -j${JOBS} \
    CC=clang-14 \
    HOSTCC=clang-14 \
    LLVM=1 \
    LLVM_IAS=1 \
    Image.gz-dtb 2>&1 | tee /work/out/kernel_build.log

if [ -f /work/out/arch/arm64/boot/Image.gz-dtb ]; then
    BUILD_END=$(date +%s)
    BUILD_TIME=$((BUILD_END - BUILD_START))
    IMAGE_SIZE=$(ls -lh /work/out/arch/arm64/boot/Image.gz-dtb | awk '{print $5}')
    echo ""
    echo "✓ KERNEL IMAGE COMPILED SUCCESSFULLY!"
    echo "  Build time: ${BUILD_TIME}s"
    echo "  Image size: ${IMAGE_SIZE}"
else
    echo "✗ Kernel image compilation failed"
    tail -50 /work/out/kernel_build.log
    exit 1
fi
echo ""

# Build kernel modules
echo "[5/6] Compiling kernel modules..."
make O=/work/out -j${JOBS} \
    CC=clang-14 \
    HOSTCC=clang-14 \
    LLVM=1 \
    modules 2>&1 | tee /work/out/modules_build.log

echo "✓ Kernel modules compiled"
echo ""

# Install modules
echo "[6/6] Installing kernel modules..."
make O=/work/out \
    INSTALL_MOD_PATH=/work/out/modules \
    INSTALL_MOD_STRIP=1 \
    modules_install

MODULE_COUNT=$(find /work/out/modules -name "*.ko" 2>/dev/null | wc -l)
echo "✓ Installed ${MODULE_COUNT} kernel modules"
echo ""

# Extract kernel version string
echo "Extracting kernel version info..."
strings /work/out/arch/arm64/boot/Image.gz-dtb | grep "Linux version" | head -1 > /work/out/kernel_version.txt
cat /work/out/kernel_version.txt
echo ""

# Fix permissions for macOS host
chmod -R 777 /work/out

echo "✓ Kernel build complete!"
EOFSCRIPT

    chmod +x /tmp/docker_kernel_build_los20.sh

    # Run Docker build
    if docker run --rm \
        -v "${KERNEL_SRC}":/work/kernel-source \
        -v "${OUTPUT_DIR}":/work/out \
        -v /tmp/docker_kernel_build_los20.sh:/build_kernel.sh:ro \
        -e DEFCONFIG="$DEFCONFIG" \
        nethunter-clang14 \
        bash /build_kernel.sh; then
        print_success "[2.3.2] Kernel compilation complete"
    else
        print_error "Kernel compilation failed"
        exit 1
    fi

    echo ""
}

# Verify build output
verify_build() {
    print_header "Task Group 2.4: Build Verification"

    # Check kernel image
    print_info "[2.4.1] Verifying kernel image..."
    if [ -f "${OUTPUT_DIR}/arch/arm64/boot/Image.gz-dtb" ]; then
        IMAGE_SIZE=$(ls -lh "${OUTPUT_DIR}/arch/arm64/boot/Image.gz-dtb" | awk '{print $5}')
        IMAGE_SIZE_BYTES=$(stat -f%z "${OUTPUT_DIR}/arch/arm64/boot/Image.gz-dtb" 2>/dev/null || stat -c%s "${OUTPUT_DIR}/arch/arm64/boot/Image.gz-dtb")

        if [ $IMAGE_SIZE_BYTES -gt 10485760 ]; then  # > 10MB
            print_success "Kernel image: ${IMAGE_SIZE}"
        else
            print_warning "Kernel image seems small: ${IMAGE_SIZE}"
        fi
    else
        print_error "Kernel image not found"
        exit 1
    fi

    # Check modules
    print_info "[2.4.2] Verifying kernel modules..."
    MODULE_COUNT=$(find "${OUTPUT_DIR}/modules" -name "*.ko" 2>/dev/null | wc -l | xargs)
    if [ $MODULE_COUNT -gt 0 ]; then
        print_success "Kernel modules: ${MODULE_COUNT}"
    else
        print_warning "No kernel modules found"
    fi

    # Check kernel version
    print_info "[2.4.3] Checking kernel version..."
    if [ -f "${OUTPUT_DIR}/kernel_version.txt" ]; then
        cat "${OUTPUT_DIR}/kernel_version.txt"

        # Verify Clang was used
        if grep -q "clang" "${OUTPUT_DIR}/kernel_version.txt"; then
            print_success "Kernel built with Clang (verified)"
        else
            print_warning "Clang version string not found in kernel"
        fi
    fi

    echo ""
}

# Create build summary
create_summary() {
    print_header "Build Summary"

    BUILD_TIME_END=$(date +%s)
    TOTAL_TIME=$((BUILD_TIME_END - BUILD_TIME_START))
    MINUTES=$((TOTAL_TIME / 60))
    SECONDS=$((TOTAL_TIME % 60))

    cat > "${OUTPUT_DIR}/BUILD_SUMMARY.txt" << EOFSUMMARY
LineageOS 20 Kernel Build Summary
==================================

Build Date: $(date)
Build Duration: ${MINUTES}m ${SECONDS}s

Kernel Information:
$(cat "${OUTPUT_DIR}/kernel_version.txt" 2>/dev/null || echo "Version info not available")

Build Configuration:
- Defconfig: $DEFCONFIG
- Toolchain: Clang 14 + LLVM
- Architecture: ARM64
- Jobs: $JOBS

Build Artifacts:
- Kernel Image: ${OUTPUT_DIR}/arch/arm64/boot/Image.gz-dtb
- Image Size: $(ls -lh "${OUTPUT_DIR}/arch/arm64/boot/Image.gz-dtb" 2>/dev/null | awk '{print $5}' || echo "N/A")
- Modules: ${MODULE_COUNT} modules installed
- Output Directory: ${OUTPUT_DIR}

Build Logs:
- Kernel: ${OUTPUT_DIR}/kernel_build.log
- Modules: ${OUTPUT_DIR}/modules_build.log

Next Steps:
1. Package kernel with AnyKernel3 (Plan 01-02)
2. Flash on device and verify boot (Plan 01-03)

Build completed successfully!
EOFSUMMARY

    echo -e "${GREEN}Build Artifacts:${NC}"
    echo -e "  📦 Kernel Image: ${OUTPUT_DIR}/arch/arm64/boot/Image.gz-dtb"
    echo -e "  📦 Modules: ${MODULE_COUNT} modules"
    echo -e "  📄 Summary: ${OUTPUT_DIR}/BUILD_SUMMARY.txt"
    echo ""
    echo -e "${CYAN}Total build time: ${MINUTES}m ${SECONDS}s${NC}"
    echo ""
    echo -e "${GREEN}✓ Kernel build complete!${NC}"
}

# Main execution
main() {
    print_header "LineageOS 20 Kernel Build for Lavender"
    echo -e "${CYAN}Kernel: Linux 4.19.x${NC}"
    echo -e "${CYAN}Toolchain: Clang 14 + LLVM${NC}"
    echo -e "${CYAN}Device: Xiaomi Redmi Note 7 (lavender)${NC}"
    echo ""

    check_prerequisites
    build_docker_image
    prepare_build
    build_kernel
    verify_build
    create_summary

    print_success "All tasks completed successfully!"
}

# Execute main function
main "$@"
