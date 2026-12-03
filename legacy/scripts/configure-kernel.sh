#!/bin/bash
# Configure Kernel for Kali NetHunter
# Redmi Note 7 (lavender) - WiFi/BT Attack Support
# Author: NetHunter Build Team
# Date: 2025-10-17

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
BUILD_DIR="${HOME}/nethunter-build"
KERNEL_DIR=""

print_header() {
    echo -e "${BLUE}================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================================${NC}"
}

print_success() { echo -e "${GREEN}✓ $1${NC}"; }
print_warning() { echo -e "${YELLOW}⚠ $1${NC}"; }
print_error() { echo -e "${RED}✗ $1${NC}"; }

usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Configure kernel with NetHunter features and WiFi drivers

OPTIONS:
    --kernel-dir DIR        Path to kernel source directory
    --kernel-4.9            Use kernel 4.9 configuration
    --kernel-4.19           Use kernel 4.19 configuration
    --interactive           Run menuconfig after applying patches
    --drivers-only          Only configure WiFi drivers
    -h, --help              Show this help

EXAMPLES:
    # Configure kernel 4.19 interactively
    $0 --kernel-4.19 --interactive

    # Configure kernel at specific path
    $0 --kernel-dir ~/nethunter-build/kernels/android_kernel_xiaomi_sdm660_4.19

EOF
    exit 1
}

# Parse arguments
KERNEL_VERSION=""
INTERACTIVE=false
DRIVERS_ONLY=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --kernel-dir)
            KERNEL_DIR="$2"
            shift 2
            ;;
        --kernel-4.9)
            KERNEL_VERSION="4.9"
            shift
            ;;
        --kernel-4.19)
            KERNEL_VERSION="4.19"
            shift
            ;;
        --interactive)
            INTERACTIVE=true
            shift
            ;;
        --drivers-only)
            DRIVERS_ONLY=true
            shift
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
    )

    for dir in "${kernel_dirs[@]}"; do
        if [ -d "$dir" ]; then
            KERNEL_DIR="$dir"
            print_success "Found kernel at: $KERNEL_DIR"
            return
        fi
    done

    print_error "No kernel directory found"
    print_warning "Please specify with --kernel-dir or run sync-sources.sh first"
    exit 1
}

check_kernel_dir() {
    if [ ! -d "$KERNEL_DIR" ]; then
        print_error "Kernel directory not found: $KERNEL_DIR"
        exit 1
    fi

    if [ ! -f "$KERNEL_DIR/Makefile" ]; then
        print_error "Invalid kernel directory (no Makefile found)"
        exit 1
    fi

    cd "$KERNEL_DIR"
    print_success "Using kernel directory: $KERNEL_DIR"
}

create_nethunter_config() {
    print_header "Creating NetHunter Configuration Fragment"

    cat > nethunter_additions.config << 'EOF'
# Kali NetHunter Kernel Configuration
# For Xiaomi Redmi Note 7 (lavender)

# ===== GENERAL SETUP =====
CONFIG_EXPERT=y
CONFIG_EMBEDDED=y

# ===== NETWORKING CORE =====
CONFIG_PACKET=y
CONFIG_UNIX=y
CONFIG_INET=y
CONFIG_XFRM_USER=y
CONFIG_NET_KEY=y
CONFIG_NET_SCHED=y
CONFIG_NET_CLS=y
CONFIG_NETFILTER=y
CONFIG_NETFILTER_ADVANCED=y

# ===== WIRELESS =====
CONFIG_WIRELESS=y
CONFIG_WIRELESS_EXT=y
CONFIG_WEXT_CORE=y
CONFIG_WEXT_PROC=y
CONFIG_WEXT_SPY=y
CONFIG_WEXT_PRIV=y
CONFIG_CFG80211=y
CONFIG_CFG80211_WEXT=y
CONFIG_CFG80211_DEFAULT_PS=y
CONFIG_MAC80211=y
CONFIG_MAC80211_MESH=y
CONFIG_MAC80211_HAS_RC=y
CONFIG_MAC80211_RC_MINSTREL=y
CONFIG_MAC80211_RC_DEFAULT_MINSTREL=y

# ===== BLUETOOTH =====
CONFIG_BT=y
CONFIG_BT_BREDR=y
CONFIG_BT_RFCOMM=y
CONFIG_BT_RFCOMM_TTY=y
CONFIG_BT_BNEP=y
CONFIG_BT_BNEP_MC_FILTER=y
CONFIG_BT_BNEP_PROTO_FILTER=y
CONFIG_BT_CMTP=y
CONFIG_BT_HIDP=y

# Bluetooth HCI drivers
CONFIG_BT_HCIBTUSB=y
CONFIG_BT_HCIBTUSB_BCM=y
CONFIG_BT_HCIBTUSB_RTL=y
CONFIG_BT_HCIUART=y
CONFIG_BT_HCIUART_H4=y
CONFIG_BT_HCIUART_BCSP=y
CONFIG_BT_HCIUART_ATH3K=y
CONFIG_BT_HCIUART_LL=y
CONFIG_BT_HCIBCM203X=y
CONFIG_BT_HCIBPA10X=y
CONFIG_BT_HCIBFUSB=y
CONFIG_BT_HCIVHCI=y

# ===== USB SUPPORT =====
CONFIG_USB_SUPPORT=y
CONFIG_USB=y
CONFIG_USB_ANNOUNCE_NEW_DEVICES=y
CONFIG_USB_MON=y

# USB Gadget
CONFIG_USB_GADGET=y
CONFIG_USB_CONFIGFS=y
CONFIG_USB_CONFIGFS_SERIAL=y
CONFIG_USB_CONFIGFS_ACM=y
CONFIG_USB_CONFIGFS_OBEX=y
CONFIG_USB_CONFIGFS_NCM=y
CONFIG_USB_CONFIGFS_ECM=y
CONFIG_USB_CONFIGFS_RNDIS=y
CONFIG_USB_CONFIGFS_MASS_STORAGE=y
CONFIG_USB_CONFIGFS_F_LB_SS=y
CONFIG_USB_CONFIGFS_F_FS=y
CONFIG_USB_CONFIGFS_F_HID=y
CONFIG_USB_CONFIGFS_F_PRINTER=y
CONFIG_USB_CONFIGFS_UEVENT=y

# USB Serial (for SDR and serial devices)
CONFIG_USB_SERIAL=y
CONFIG_USB_SERIAL_GENERIC=y
CONFIG_USB_SERIAL_CP210X=y
CONFIG_USB_SERIAL_FTDI_SIO=y
CONFIG_USB_SERIAL_PL2303=y
CONFIG_USB_SERIAL_CH341=y
CONFIG_USB_SERIAL_ARK3116=y

# USB Network adapters
CONFIG_USB_NET_DRIVERS=y
CONFIG_USB_CATC=y
CONFIG_USB_KAWETH=y
CONFIG_USB_PEGASUS=y
CONFIG_USB_RTL8150=y
CONFIG_USB_RTL8152=y
CONFIG_USB_NET_AX8817X=y
CONFIG_USB_NET_DM9601=y
CONFIG_USB_NET_SR9800=y
CONFIG_USB_NET_SMSC75XX=y
CONFIG_USB_NET_SMSC95XX=y
CONFIG_USB_NET_MCS7830=y

# ===== WIFI DRIVERS - REALTEK =====
CONFIG_WLAN=y
CONFIG_WLAN_VENDOR_REALTEK=y

# RTL8188EU (monitor mode + injection)
CONFIG_RTL8188EU=m

# RTL8192EU
CONFIG_RTL8192EU=m

# RTL8192CU
CONFIG_RTL8192CU=m

# RTL8XXXU (generic Realtek USB)
CONFIG_RTL8XXXU=m
CONFIG_RTL8XXXU_UNTESTED=y

# RTL8723 series
CONFIG_RTL8723AU=m
CONFIG_RTL8723BS=m

# ===== WIFI DRIVERS - RALINK =====
CONFIG_WLAN_VENDOR_RALINK=y
CONFIG_RT2X00=m
CONFIG_RT2500USB=m
CONFIG_RT73USB=m
CONFIG_RT2800USB=m
CONFIG_RT2800USB_RT33XX=y
CONFIG_RT2800USB_RT35XX=y
CONFIG_RT2800USB_RT3573=y
CONFIG_RT2800USB_RT53XX=y
CONFIG_RT2800USB_RT55XX=y
CONFIG_RT2800USB_UNKNOWN=y

# ===== WIFI DRIVERS - MEDIATEK =====
CONFIG_WLAN_VENDOR_MEDIATEK=y
CONFIG_MT7601U=m
CONFIG_MT76x0U=m
CONFIG_MT76x2U=m

# ===== WIFI DRIVERS - ATHEROS =====
CONFIG_WLAN_VENDOR_ATH=y
CONFIG_ATH_COMMON=m
CONFIG_ATH9K_HTC=m
CONFIG_ATH9K_HTC_DEBUGFS=y
CONFIG_ATH6KL=m
CONFIG_ATH6KL_USB=m

# ===== NETWORK DEVICE SUPPORT =====
CONFIG_NETDEVICES=y
CONFIG_NET_CORE=y
CONFIG_TUN=y
CONFIG_VETH=y

# PPP Support
CONFIG_PPP=y
CONFIG_PPP_BSDCOMP=y
CONFIG_PPP_DEFLATE=y
CONFIG_PPP_FILTER=y
CONFIG_PPP_MPPE=y
CONFIG_PPP_MULTILINK=y
CONFIG_PPPOE=y
CONFIG_PPTP=y
CONFIG_PPPOL2TP=y
CONFIG_PPP_ASYNC=y
CONFIG_PPP_SYNC_TTY=y

# ===== FILESYSTEMS =====
CONFIG_NETWORK_FILESYSTEMS=y
CONFIG_NFS_FS=y
CONFIG_NFS_V2=y
CONFIG_NFS_V3=y
CONFIG_NFS_V3_ACL=y
CONFIG_NFS_V4=y
CONFIG_NFS_V4_1=y
CONFIG_NFS_V4_2=y
CONFIG_ROOT_NFS=y
CONFIG_NFS_FSCACHE=y

CONFIG_NFSD=m
CONFIG_NFSD_V3=y
CONFIG_NFSD_V3_ACL=y
CONFIG_NFSD_V4=y

# CIFS
CONFIG_CIFS=m
CONFIG_CIFS_STATS=y
CONFIG_CIFS_WEAK_PW_HASH=y
CONFIG_CIFS_UPCALL=y
CONFIG_CIFS_XATTR=y
CONFIG_CIFS_POSIX=y

# ===== ANDROID SPECIFIC =====
CONFIG_ANDROID=y
CONFIG_ANDROID_BINDER_IPC=y
CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"

# ===== HID SUPPORT =====
CONFIG_HID=y
CONFIG_HIDRAW=y
CONFIG_UHID=y
CONFIG_HID_GENERIC=y
CONFIG_HID_LOGITECH=y
CONFIG_HID_MICROSOFT=y

# ===== POWER MANAGEMENT =====
CONFIG_PM=y
CONFIG_PM_SLEEP=y
CONFIG_SUSPEND=y
CONFIG_PM_WAKELOCKS=y
CONFIG_PM_WAKELOCKS_LIMIT=0
CONFIG_PM_WAKELOCKS_GC=y

# ===== SECURITY =====
CONFIG_SECURITY=y
CONFIG_SECURITYFS=y
CONFIG_SECURITY_NETWORK=y

# ===== NETFILTER =====
CONFIG_NETFILTER_XT_TARGET_TCPMSS=y
CONFIG_NETFILTER_XT_MATCH_TCPMSS=y
CONFIG_NETFILTER_XT_MATCH_LIMIT=y
CONFIG_NETFILTER_XT_MATCH_MAC=y
CONFIG_NETFILTER_XT_MATCH_MULTIPORT=y
CONFIG_NETFILTER_XT_MATCH_STATE=y
CONFIG_IP_NF_IPTABLES=y
CONFIG_IP_NF_FILTER=y
CONFIG_IP_NF_TARGET_REJECT=y
CONFIG_IP_NF_NAT=y
CONFIG_IP_NF_TARGET_MASQUERADE=y

# ===== DEBUG OPTIONS (optional) =====
# CONFIG_DEBUG_INFO=y
# CONFIG_FRAME_POINTER=y

EOF

    print_success "NetHunter configuration fragment created"
}

backup_existing_config() {
    if [ -f ".config" ]; then
        local backup=".config.backup-$(date +%Y%m%d-%H%M%S)"
        cp .config "$backup"
        print_success "Backed up existing config to: $backup"
    fi
}

setup_defconfig() {
    print_header "Setting up Base Defconfig"

    # Check for lavender defconfig
    local defconfig_paths=(
        "arch/arm64/configs/lavender_defconfig"
        "arch/arm64/configs/vendor/xiaomi/lavender.config"
        "arch/arm64/configs/vendor/sdm660-perf_defconfig"
        "arch/arm64/configs/sdm660-perf_defconfig"
    )

    local found_defconfig=""
    for path in "${defconfig_paths[@]}"; do
        if [ -f "$path" ]; then
            found_defconfig="$path"
            break
        fi
    done

    if [ -z "$found_defconfig" ]; then
        print_warning "No lavender defconfig found, creating one..."

        # Try to copy from vendor sdm660
        if [ -f "arch/arm64/configs/vendor/sdm660-perf_defconfig" ]; then
            cp arch/arm64/configs/vendor/sdm660-perf_defconfig arch/arm64/configs/lavender_defconfig
            print_success "Created lavender_defconfig from sdm660-perf"
            found_defconfig="arch/arm64/configs/lavender_defconfig"
        else
            print_error "Cannot find suitable base defconfig"
            exit 1
        fi
    else
        print_success "Found defconfig: $found_defconfig"

        # Copy to lavender_defconfig if not already there
        if [ "$found_defconfig" != "arch/arm64/configs/lavender_defconfig" ]; then
            cp "$found_defconfig" arch/arm64/configs/lavender_defconfig
            print_success "Copied to lavender_defconfig"
        fi
    fi

    # Apply defconfig
    export ARCH=arm64
    export SUBARCH=arm64
    make lavender_defconfig

    print_success "Base defconfig applied"
}

merge_nethunter_config() {
    if [ "$DRIVERS_ONLY" = true ]; then
        print_warning "Skipping NetHunter config merge (drivers only mode)"
        return
    fi

    print_header "Merging NetHunter Configuration"

    if [ ! -f "scripts/kconfig/merge_config.sh" ]; then
        print_error "merge_config.sh not found"
        print_warning "Manually apply nethunter_additions.config"
        return
    fi

    ./scripts/kconfig/merge_config.sh .config nethunter_additions.config

    print_success "NetHunter configuration merged"
}

setup_wifi_drivers() {
    print_header "Setting up WiFi Driver Sources"

    local driver_source="${BUILD_DIR}/drivers"

    if [ ! -d "$driver_source" ]; then
        print_warning "Driver source directory not found: $driver_source"
        print_warning "Run sync-sources.sh to download drivers"
        return
    fi

    mkdir -p drivers/net/wireless/realtek

    # RTL8188EUS
    if [ -d "${driver_source}/rtl8188eus" ] && [ ! -d "drivers/net/wireless/realtek/rtl8188eus" ]; then
        print_warning "Copying rtl8188eus driver..."
        cp -r "${driver_source}/rtl8188eus" drivers/net/wireless/realtek/
        print_success "rtl8188eus driver copied"
    fi

    # RTL88XXAU
    if [ -d "${driver_source}/rtl88XXau" ] && [ ! -d "drivers/net/wireless/realtek/rtl88XXau" ]; then
        print_warning "Copying rtl88XXau driver..."
        cp -r "${driver_source}/rtl88XXau" drivers/net/wireless/realtek/
        print_success "rtl88XXau driver copied"
    fi

    # RTL8188FU
    if [ -d "${driver_source}/rtl8188fu" ] && [ ! -d "drivers/net/wireless/realtek/rtl8188fu" ]; then
        print_warning "Copying rtl8188fu driver..."
        cp -r "${driver_source}/rtl8188fu" drivers/net/wireless/realtek/
        print_success "rtl8188fu driver copied"
    fi

    # Update Kconfig
    local kconfig_file="drivers/net/wireless/realtek/Kconfig"
    if [ -f "$kconfig_file" ]; then
        if ! grep -q "rtl8188eus" "$kconfig_file"; then
            cat >> "$kconfig_file" << 'EOF'

source "drivers/net/wireless/realtek/rtl8188eus/Kconfig"
source "drivers/net/wireless/realtek/rtl88XXau/Kconfig"
source "drivers/net/wireless/realtek/rtl8188fu/Kconfig"
EOF
            print_success "Updated Kconfig for external drivers"
        fi
    fi

    # Update Makefile
    local makefile="drivers/net/wireless/realtek/Makefile"
    if [ -f "$makefile" ]; then
        if ! grep -q "rtl8188eus" "$makefile"; then
            cat >> "$makefile" << 'EOF'

obj-$(CONFIG_RTL8188EU) += rtl8188eus/
obj-$(CONFIG_88XXAU) += rtl88XXau/
obj-$(CONFIG_RTL8188FU) += rtl8188fu/
EOF
            print_success "Updated Makefile for external drivers"
        fi
    fi
}

run_menuconfig() {
    if [ "$INTERACTIVE" = false ]; then
        return
    fi

    print_header "Running Interactive Configuration"

    export ARCH=arm64
    export SUBARCH=arm64

    make menuconfig

    print_success "Interactive configuration completed"
}

verify_configuration() {
    print_header "Verifying Configuration"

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
        print_warning "Some NetHunter features may not work"
    else
        print_success "All critical options are enabled"
    fi

    # Check WiFi drivers
    echo
    echo "WiFi Driver Configuration:"
    grep "CONFIG_RTL" .config | grep -E "=m|=y" || echo "  No Realtek drivers found"
    grep "CONFIG_RT2" .config | grep -E "=m|=y" || echo "  No Ralink drivers found"
    grep "CONFIG_MT76" .config | grep -E "=m|=y" || echo "  No MediaTek drivers found"
}

show_next_steps() {
    print_header "Configuration Complete!"

    echo
    echo "Kernel configured at: ${YELLOW}${KERNEL_DIR}${NC}"
    echo
    echo "Configuration files:"
    echo "  - ${YELLOW}.config${NC} - Final kernel configuration"
    echo "  - ${YELLOW}nethunter_additions.config${NC} - NetHunter additions"
    echo
    echo "Next steps:"
    echo
    echo "1. Review configuration (optional):"
    echo "   ${YELLOW}make menuconfig${NC}"
    echo
    echo "2. Build kernel:"
    echo "   ${YELLOW}./scripts/build-kernel.sh${NC}"
    echo
    echo "3. Or manually build:"
    echo "   ${YELLOW}cd ${KERNEL_DIR}${NC}"
    echo "   ${YELLOW}make -j\$(nproc) Image.gz-dtb${NC}"
    echo
}

# Main execution
main() {
    print_header "NetHunter Kernel Configuration"

    detect_kernel_dir
    check_kernel_dir

    echo "Kernel: $KERNEL_DIR"
    echo "Interactive: $INTERACTIVE"
    echo

    backup_existing_config
    create_nethunter_config
    setup_defconfig
    setup_wifi_drivers
    merge_nethunter_config
    run_menuconfig
    verify_configuration

    show_next_steps
}

main "$@"
