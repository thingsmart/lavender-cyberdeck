#!/bin/bash
# Build the 4.19 NetHunter kernel for lavender (Redmi Note 7) inside Docker.
#
# Adds on top of lavender_defconfig: mac80211 + ath9k_htc (AR9271, as modules),
# cfg80211 wext, Bluetooth attacks (BNEP/HIDP/RFCOMM), USB HID gadget, NFS.
#
# Output:  out-los20/arch/arm64/boot/Image.gz-dtb  +  out-los20/modules/lib/modules/
# No AnyKernel3 ZIP: this device is SAR with ramdisk_size=0, flash with magiskboot (D-01/D-03).
#
# Toolchain: GCC 11 (aarch64-linux-gnu-) + ccache, in the image nethunter-lavender-builder:22.04.
#
# Source: pix106 SouthWest 4.19 at a pinned commit (KERNEL_BASE_COMMIT) + patches/kernel/*.patch,
# checked out and built in Docker volumes (ext4, case-sensitive). The kernel has files that differ only
# in case (xt_TCPMSS.c / xt_tcpmss.c, ...): on the Mac's APFS one of each pair is lost, so neither the
# source nor the O= tree may live on the Mac. Only the artifacts are copied to out-los20/.
#
# Environment options:
#   CLEAN=1          wipe the build tree first (full rebuild, ~40 min). Default: incremental.
#   JOBS=N           parallel jobs inside the container. Default: nproc of the container.
#   REBUILD_IMAGE=1  rebuild the Docker builder image even if it exists.
#   KERNEL_SOURCE=   auto (default) | local | upstream — where to fetch the base commit from:
#                    local = Kernel/kernel-lavender-4.19 (git objects only), upstream = GitHub (~250 MB).
#   RESET_SRC=1      delete the source volume and fetch again.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOCAL_KERNEL_GIT="$PROJECT_DIR/Kernel/kernel-lavender-4.19"
PATCH_DIR="$PROJECT_DIR/patches/kernel"
KERNEL_BASE_URL="https://github.com/pix106/android_kernel_xiaomi_southwest-4.19"
KERNEL_BASE_COMMIT="14aecc1db036ed0a442bd7671d2559f69ac591ba"   # "configs: bump to SouthWest 3.18.2"
OUT_DIR="$PROJECT_DIR/out-los20"
BUILD_DIR="$OUT_DIR/.build"            # generated files (config fragment, in-container script)
DOCKERFILE="$PROJECT_DIR/docker/Dockerfile.builder"

IMAGE="nethunter-lavender-builder:22.04"
CONTAINER="nh419-lavender-build"
CCACHE_VOLUME="nh-lavender-ccache"
SRC_VOLUME="nh-lavender-src"      # /src/kernel: git checkout (base + patches)
OUT_VOLUME="nh-lavender-out"      # /out: kbuild O= tree (incremental builds)

CLEAN="${CLEAN:-0}"
JOBS="${JOBS:-}"
REBUILD_IMAGE="${REBUILD_IMAGE:-0}"
KERNEL_SOURCE="${KERNEL_SOURCE:-auto}"
RESET_SRC="${RESET_SRC:-0}"
if [ "$KERNEL_SOURCE" = auto ]; then
    [ -d "$LOCAL_KERNEL_GIT/.git" ] && KERNEL_SOURCE=local || KERNEL_SOURCE=upstream
fi

die() { echo "ERROR: $*" >&2; exit 1; }

# --- Pre-flight checks --------------------------------------------------------
case "$KERNEL_SOURCE" in
    local)    [ -d "$LOCAL_KERNEL_GIT/.git" ] || die "KERNEL_SOURCE=local but $LOCAL_KERNEL_GIT is not a git repo" ;;
    upstream) ;;
    *)        die "KERNEL_SOURCE must be auto, local or upstream" ;;
esac
ls "$PATCH_DIR"/*.patch >/dev/null 2>&1 || die "No patches in $PATCH_DIR"
command -v docker >/dev/null  || die "docker CLI not found"
docker info >/dev/null 2>&1   || die "Docker daemon not running — start Docker Desktop (open -a Docker)"

if [ -n "$(docker ps -q --filter "name=^/${CONTAINER}$")" ]; then
    die "A build is already running in container '$CONTAINER' (docker logs -f $CONTAINER)"
fi
# A stopped leftover with the same name would block --name; remove it.
docker rm "$CONTAINER" >/dev/null 2>&1 || true

echo "Docker:        $(docker --version)"
echo "Kernel source: $KERNEL_SOURCE @ ${KERNEL_BASE_COMMIT:0:12} + $(ls "$PATCH_DIR"/*.patch | wc -l | xargs) patches"
echo "Output:        $OUT_DIR"
echo "Image:         $IMAGE   Container: $CONTAINER"
echo "Volumes:       src=$SRC_VOLUME out=$OUT_VOLUME ccache=$CCACHE_VOLUME"
echo "Mode:          $([ "$CLEAN" = 1 ] && echo 'CLEAN' || echo 'incremental')"
echo ""

# --- Builder image (built once, reused) ----------------------------------------
if [ "$REBUILD_IMAGE" = 1 ] || ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    echo "Building Docker image $IMAGE ..."
    docker build -t "$IMAGE" -f "$DOCKERFILE" "$PROJECT_DIR/docker"
fi

mkdir -p "$BUILD_DIR"

# --- NetHunter config fragment (merged on top of lavender_defconfig) ----------
cat > "$BUILD_DIR/nethunter.config" << 'NHCONFIG'
# === Toolchain ===
# lavender_defconfig targets Clang and sets CC_WERROR=y: with GCC 11 every new
# warning becomes fatal (crc32 missing-attributes, lpm-levels unused-result, ...).
# CONFIG_CC_WERROR is not set
# CONFIG_LLVM_POLLY is not set

# === Binder devices ===
# With binderfs the kernel creates NO /dev/binder|hwbinder|vndbinder misc devices. Android 10
# (LOS 17.1) needs the classic devices; crDroid 14 boots with them too, so binderfs stays off.
# CONFIG_ANDROID_BINDERFS is not set

# === Boot: crDroid 14 / Android 14 on the legacy SAR bootloader ===
# The lavender bootloader appends skip_initramfs; the ROM has a real ramdisk
# (2SI + Magisk). Without this the kernel skips it and panics mounting root.
CONFIG_INITRAMFS_IGNORE_SKIP_FLAG=y

# === Internal WiFi (WCN3990 via ICNSS) ===
# lavender_defconfig disables qcacld; crDroid's vendor expects it built in
# (init.target.rc only tries an absent /vendor/lib/modules/wlan.ko).
CONFIG_QCA_CLD_WLAN=y
CONFIG_QCA_CLD_WLAN_PROFILE="default"

# === WiFi vendor gate — REQUIRED FIRST, enables entire ATH driver tree ===
CONFIG_WLAN_VENDOR_ATH=y

# === WiFi Monitor Mode + ath9k_htc (AR9271 / TP-Link TL-WN722N v1) ===
# Built as modules (=m) so the Magisk module's service.sh can insmod them at boot
CONFIG_WIRELESS=y
CONFIG_WLAN=y
CONFIG_CFG80211=y
CONFIG_CFG80211_WEXT=y
CONFIG_MAC80211=y
CONFIG_MAC80211_RC_MINSTREL=y
CONFIG_MAC80211_RC_MINSTREL_HT=y
CONFIG_MAC80211_RC_DEFAULT_MINSTREL=y
CONFIG_WIRELESS_EXT=y
CONFIG_WEXT_CORE=y
CONFIG_WEXT_PROC=y
CONFIG_WEXT_SPY=y
CONFIG_WEXT_PRIV=y
CONFIG_ATH_COMMON=m
CONFIG_ATH9K_HW=m
CONFIG_ATH9K_COMMON=m
CONFIG_ATH9K_HTC=m

# === Bluetooth attacks (BadBT / HID over BT) ===
CONFIG_BT_BNEP=y
CONFIG_BT_BNEP_MC_FILTER=y
CONFIG_BT_BNEP_PROTO_FILTER=y
CONFIG_BT_HIDP=y
CONFIG_BT_HS=y
CONFIG_BT_RFCOMM=y
# External USB Bluetooth dongles (the internal WCN3990 BT is not exposed as HCI to Linux).
# Modules, packaged in the nethunter-kernel-modules Magisk module.
CONFIG_BT_HCIBTUSB=m
CONFIG_BT_HCIBTUSB_BCM=y
CONFIG_BT_HCIBTUSB_RTL=y

# === USB HID Gadget (Rubber Ducky / HID attacks) ===
CONFIG_USB_CONFIGFS_F_HID=y
CONFIG_USB_GADGET=y
CONFIG_USB_CONFIGFS=y

# === NFS (NetHunter chroot) ===
# Menu gate: lavender_defconfig disables it, which silently drops every NFS option
CONFIG_NETWORK_FILESYSTEMS=y
CONFIG_NFS_FS=y
CONFIG_NFS_V3=y
CONFIG_NFS_V4=y
CONFIG_NFSD=y

# === Module loading (required for insmod of ATH modules) ===
CONFIG_MODULES=y
CONFIG_MODULE_UNLOAD=y
CONFIG_MODVERSIONS=y

# === Packet injection / raw sockets ===
CONFIG_PACKET=y
CONFIG_PACKET_DIAG=y
CONFIG_UNIX=y
NHCONFIG

# --- In-container build script ---------------------------------------------------
cat > "$BUILD_DIR/docker_build.sh" << 'EOFSCRIPT'
#!/bin/bash
set -euo pipefail

KDIR=/src/kernel                 # volume nh-lavender-src (case-sensitive)
OUT=/out                         # volume nh-lavender-out (case-sensitive)
EXPORT=/work/out-los20           # artifacts for the Mac-side scripts
NH_CONFIG=/work/out-los20/.build/nethunter.config
PATCHES=(/work/patches/kernel/*.patch)
JOBS="${JOBS:-$(nproc)}"

# GCC cross toolchain through ccache. Passed on the make command line, because
# the kernel Makefile ignores CC/LD/... exported in the environment.
MAKE_ARGS=(
    O="$OUT"
    ARCH=arm64
    CROSS_COMPILE=aarch64-linux-gnu-
    CROSS_COMPILE_ARM32=arm-linux-gnueabihf-
    CC="ccache aarch64-linux-gnu-gcc"
    HOSTCC="ccache gcc"
)

echo "=============================================="
echo "  NetHunter 4.19 Kernel Build for lavender"
echo "  Jobs: $JOBS | $(date)"
echo "  $(aarch64-linux-gnu-gcc --version | head -1)"
echo "=============================================="

# 0. Source: base commit + patches, re-applied only when the patch set changes
echo "[0/5] Kernel source ($KERNEL_SOURCE @ ${KERNEL_BASE_COMMIT:0:12})"
git config --global --add safe.directory '*'
export GIT_COMMITTER_NAME=nh-build GIT_COMMITTER_EMAIL=nh-build@localhost
if [ "${RESET_SRC:-0}" = 1 ]; then rm -rf "$KDIR"; fi
[ -d "$KDIR/.git" ] || git init -q "$KDIR"
cd "$KDIR"
if ! git cat-file -e "$KERNEL_BASE_COMMIT^{commit}" 2>/dev/null; then
    if [ "$KERNEL_SOURCE" = local ]; then
        echo "  fetching base from the local repo (git objects only)..."
        git fetch -q --depth 1 --upload-pack="git -c uploadpack.allowAnySHA1InWant=true upload-pack" \
            file:///work/Kernel/kernel-lavender-4.19 "$KERNEL_BASE_COMMIT"
    else
        echo "  fetching base from $KERNEL_BASE_URL ..."
        git fetch -q --depth 1 "$KERNEL_BASE_URL" "$KERNEL_BASE_COMMIT"
    fi
fi
STAMP=$( { echo "$KERNEL_BASE_COMMIT"; cat "${PATCHES[@]}"; } | sha256sum | cut -c1-16)
if [ "$(cat "$KDIR/.git/nh-patch-stamp" 2>/dev/null)" != "$STAMP" ] || [ -n "$(git status --porcelain)" ]; then
    echo "  applying ${#PATCHES[@]} patches (stamp $STAMP)"
    git am --abort >/dev/null 2>&1 || true
    git checkout -q -f -B lavender-nethunter "$KERNEL_BASE_COMMIT"
    git am -q --committer-date-is-author-date "${PATCHES[@]}"
    echo "$STAMP" > "$KDIR/.git/nh-patch-stamp"
else
    echo "  up to date (stamp $STAMP)"
fi
git log --oneline "$KERNEL_BASE_COMMIT"..HEAD | sed 's/^/  /'

# 1. Optional clean
if [ "${CLEAN:-0}" = 1 ]; then
    echo "[1/5] Wiping $OUT (CLEAN=1)..."
    find "$OUT" -mindepth 1 -delete
else
    echo "[1/5] Incremental build (set CLEAN=1 for a full rebuild)"
fi
mkdir -p "$OUT"

# 2. Config: always regenerated, kbuild only rebuilds what the changed symbols touch
echo "[2/5] lavender_defconfig + NetHunter fragment..."
make "${MAKE_ARGS[@]}" lavender_defconfig
bash scripts/kconfig/merge_config.sh -m -O "$OUT" "$OUT/.config" "$NH_CONFIG"
make "${MAKE_ARGS[@]}" olddefconfig

# 3. Verify critical configs — stop now instead of after a 40-minute build
echo "[3/5] Verifying critical configs:"
FAIL=0
check() {  # check SYMBOL EXPECTED   (EXPECTED "n" = must not be set)
    local actual
    actual=$(grep -E "^CONFIG_$1=" "$OUT/.config" | cut -d= -f2 || true)
    [ -z "$actual" ] && actual=n
    if [ "$actual" = "$2" ]; then
        printf '  OK    CONFIG_%-22s = %s\n' "$1" "$actual"
    else
        printf '  FAIL  CONFIG_%-22s = %s (expected %s)\n' "$1" "$actual" "$2"
        FAIL=1
    fi
}
check MODULES            y
check MAC80211           y
check CFG80211_WEXT      y
check WLAN_VENDOR_ATH    y
check ATH9K_HTC          m
check BT_BNEP            y
check BT_HIDP            y
check BT_RFCOMM          y
check BT_HCIBTUSB        m
check USB_CONFIGFS_F_HID y
check NFS_FS             y
check CC_WERROR          n
check LLVM_POLLY         n
check ANDROID_BINDERFS   n
check INITRAMFS_IGNORE_SKIP_FLAG y
check QCA_CLD_WLAN       y
# netfilter targets lost to the case-insensitive filesystem in the old Mac-side build (MITM/tethering)
check NETFILTER_XT_TARGET_TCPMSS y
check NETFILTER_XT_TARGET_DSCP   y
check IP_NF_TARGET_TTL           y
[ "$FAIL" = 0 ] || { echo "ERROR: critical config mismatch — fix out-los20/.build/nethunter.config"; exit 1; }

# 4. Kernel image
echo "[4/5] Building Image.gz-dtb..."
START=$(date +%s)
make "${MAKE_ARGS[@]}" -j"$JOBS" Image.gz-dtb 2>&1 | tee "$EXPORT/kernel_build.log"
[ -f "$OUT/arch/arm64/boot/Image.gz-dtb" ] || { echo "ERROR: Image.gz-dtb missing"; exit 1; }
echo "OK: kernel built in $(( $(date +%s) - START ))s ($(du -h "$OUT/arch/arm64/boot/Image.gz-dtb" | cut -f1))"

# 5. Modules
echo "[5/5] Building and installing modules..."
make "${MAKE_ARGS[@]}" -j"$JOBS" modules 2>&1 | tee "$EXPORT/modules_build.log"
rm -rf "$OUT/modules"
make "${MAKE_ARGS[@]}" INSTALL_MOD_PATH="$OUT/modules" INSTALL_MOD_STRIP=1 modules_install

MODULE_COUNT=$(find "$OUT/modules" -name '*.ko' | wc -l)
echo "OK: $MODULE_COUNT modules installed"
for ko in ath9k_htc.ko ath9k_hw.ko ath9k_common.ko ath.ko; do
    f=$(find "$OUT/modules" -name "$ko" | head -1)
    if [ -n "$f" ]; then echo "  OK    $ko"; else echo "  MISSING $ko"; FAIL=1; fi
done
[ "$FAIL" = 0 ] || { echo "ERROR: required ath9k_htc modules missing"; exit 1; }

KREL=$(cat "$OUT/include/config/kernel.release" 2>/dev/null || echo unknown)

# 6. Export artifacts to the Mac (no source file names with case collisions among them)
mkdir -p "$EXPORT/arch/arm64/boot" "$EXPORT/include/config"
cp "$OUT/arch/arm64/boot/Image.gz-dtb" "$EXPORT/arch/arm64/boot/"
cp "$OUT/include/config/kernel.release" "$EXPORT/include/config/"
cp "$OUT/.config" "$OUT/Module.symvers" "$OUT/System.map" "$EXPORT/"
rm -rf "$EXPORT/modules"; cp -r "$OUT/modules" "$EXPORT/modules"
{
    echo "kernel.release: $KREL"
    echo "base:           $KERNEL_BASE_URL @ $KERNEL_BASE_COMMIT"
    echo "patches:        stamp $STAMP"
    git log --format='  %h %s' "$KERNEL_BASE_COMMIT"..HEAD
    echo "fragment:       sha256 $(sha256sum "$NH_CONFIG" | cut -c1-16)"
    echo "toolchain:      $(aarch64-linux-gnu-gcc --version | head -1)"
    echo "Image.gz-dtb:   sha256 $(sha256sum "$OUT/arch/arm64/boot/Image.gz-dtb" | cut -d' ' -f1)"
    echo "built:          $(date -u +%FT%TZ)"
} > "$EXPORT/BUILD_INFO.txt"
echo ""
echo "=============================================="
echo "  BUILD COMPLETE — $KREL"
echo "  Kernel:  out-los20/arch/arm64/boot/Image.gz-dtb"
echo "  Modules: $MODULE_COUNT (out-los20/modules/lib/modules/$KREL)"
echo "  ccache:  $(ccache -s | grep -m1 -E 'Hits:|hit rate' | xargs)"
echo "  $(date)"
echo "=============================================="
EOFSCRIPT

# --- Run --------------------------------------------------------------------------
echo "Starting Docker build (log: out-los20/nh419_docker_build.log)..."
echo ""
docker run --rm \
    --name "$CONTAINER" \
    -v "$PROJECT_DIR":/work \
    -v "$SRC_VOLUME":/src \
    -v "$OUT_VOLUME":/out \
    -v "$CCACHE_VOLUME":/ccache \
    -e CLEAN="$CLEAN" \
    -e JOBS="$JOBS" \
    -e KERNEL_SOURCE="$KERNEL_SOURCE" \
    -e KERNEL_BASE_URL="$KERNEL_BASE_URL" \
    -e KERNEL_BASE_COMMIT="$KERNEL_BASE_COMMIT" \
    -e RESET_SRC="$RESET_SRC" \
    "$IMAGE" \
    bash /work/out-los20/.build/docker_build.sh 2>&1 | tee "$OUT_DIR/nh419_docker_build.log"

echo ""
echo "Build log saved to: $OUT_DIR/nh419_docker_build.log"
