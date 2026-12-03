#!/bin/bash
set -e

PROJECT_DIR=$(pwd)

cat > /tmp/docker_kernel_build.sh << 'EOFSCRIPT'
#!/bin/bash
set -e

echo "════════════════════════════════════════════════"
echo "  BUILD KERNEL NEL CONTAINER DOCKER"
echo "════════════════════════════════════════════════"
echo ""

echo "📦 [1/7] Installazione dipendenze build..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    build-essential bc bison flex libssl-dev libncurses-dev \
    gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf \
    git python3 wget zip unzip ccache \
    device-tree-compiler kmod cpio

echo "✅ Dipendenze installate"
echo ""

echo "📂 [2/7] Verifica sorgenti kernel..."
cd /work/Kernel/KERNEL_BUILD/kali/android_kernel_xiaomi_lavender-Nethunter-v3.5

KERNEL_VERSION=$(head -4 Makefile | grep "^VERSION\|^PATCHLEVEL\|^SUBLEVEL" | cut -d= -f2 | xargs | tr ' ' '.')
echo "✅ Kernel: Linux $KERNEL_VERSION"
echo ""

echo "⚙️  [3/7] Setup ambiente..."
export ARCH=arm64
export SUBARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export CROSS_COMPILE_ARM32=arm-linux-gnueabihf-
echo "✅ Ambiente configurato ($(nproc) cores)"
echo ""

echo "🔧 [4/7] Configurazione kernel..."
make O=out clean > /dev/null 2>&1
make O=out mrproper > /dev/null 2>&1
make O=out lavender-perf_defconfig
echo "✅ Kernel configurato"
echo ""

echo "🔨 [5/7] Compilazione kernel image (20-40 min)..."
START_TIME=$(date +%s)
make O=out -j$(nproc) Image.gz-dtb 2>&1 | tee out/build.log

if [ -f out/arch/arm64/boot/Image.gz-dtb ]; then
    END_TIME=$(date +%s)
    BUILD_TIME=$((END_TIME - START_TIME))
    echo ""
    echo "✅ KERNEL COMPILATO in ${BUILD_TIME}s!"
    ls -lh out/arch/arm64/boot/Image.gz-dtb
else
    echo "❌ Build fallita"
    exit 1
fi
echo ""

echo "🔨 [6/7] Compilazione moduli..."
make O=out -j$(nproc) modules
mkdir -p out/modules
make O=out INSTALL_MOD_PATH=out/modules modules_install
MODULE_COUNT=$(find out/modules -name "*.ko" | wc -l)
echo "✅ $MODULE_COUNT moduli installati"
echo ""

echo "╔════════════════════════════════════════════════╗"
echo "║         BUILD COMPLETATA!                      ║"
echo "╚════════════════════════════════════════════════╝"
EOFSCRIPT

chmod +x /tmp/docker_kernel_build.sh

echo "🚀 Avvio build in Docker..."
docker run -it --rm \
    -v "$PROJECT_DIR":/work \
    -v /tmp/docker_kernel_build.sh:/build.sh:ro \
    ubuntu:22.04 \
    bash /build.sh
