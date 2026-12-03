#!/bin/bash
# auto_restore.sh — Restore automatico NetHunter su Redmi Note 7 (lavender)
# Esegue via ADB: fix chroot apt + flash kernel custom
# Prerequisiti: device connesso via ADB (USB o WiFi), Magisk installato, NetHunter app installata

set -e

DEVICE_IP="192.168.1.50:5555"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KERNEL_IMAGE="$PROJECT_DIR/out-los20/arch/arm64/boot/Image.gz-dtb"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
ok()   { echo -e "${GREEN}[OK]${NC} $1"; }
info() { echo -e "${CYAN}[..] $1${NC}"; }
warn() { echo -e "${YELLOW}[!!] $1${NC}"; }
fail() { echo -e "${RED}[ERR] $1${NC}"; exit 1; }

echo "=================================================="
echo "  NetHunter Lavender — Auto Restore Script"
echo "  Device: Redmi Note 7 (lavender)"
echo "  $(date)"
echo "=================================================="

# ── ADB connection ──────────────────────────────────────
info "Connessione ADB..."
adb connect "$DEVICE_IP" 2>/dev/null || true
DEVICE=$(adb devices | grep -v "List of" | grep "device$" | head -1 | awk '{print $1}')
[ -z "$DEVICE" ] && fail "Nessun device ADB trovato. Abilita USB/WiFi debugging."
ok "Device connesso: $DEVICE"
ADB="adb -s $DEVICE"

# ── Verifica root ───────────────────────────────────────
info "Verifica root Magisk..."
ROOT=$($ADB shell "su -c 'id'" 2>/dev/null | grep -c "uid=0" || true)
[ "$ROOT" -eq 0 ] && fail "Root non disponibile. Verifica Magisk."
ok "Root OK"

# ── Step 1: Fix chroot apt ──────────────────────────────
echo ""
echo "── STEP 1: Fix Kali chroot apt ──"

info "Verifica chroot montato..."
MOUNTS=$($ADB shell "su -c 'grep nhsystem /proc/mounts | wc -l'" 2>/dev/null | tr -d '\r')
if [ "${MOUNTS:-0}" -lt 6 ]; then
    warn "Chroot non montato. Apri NetHunter app e premi 'Start Kali', poi riesegui."
    warn "Salto fix apt, continuo con il kernel."
else
    ok "Chroot montato ($MOUNTS filesystem)"
    info "Push script fix apt..."
    $ADB push "$PROJECT_DIR/scripts/fix_chroot_apt.sh" /data/local/nhsystem/kali-arm64/tmp/fix_chroot_apt.sh
    info "Esecuzione fix apt nel chroot..."
    $ADB shell "su -c '
        /system/xbin/busybox_nh mount -o remount,suid /data
        /system/xbin/busybox_nh chmod +s /data/local/nhsystem/kali-arm64/usr/bin/sudo
        /system/xbin/busybox_nh chroot /data/local/nhsystem/kali-arm64 /bin/bash /tmp/fix_chroot_apt.sh
    '" 2>&1
    ok "Fix apt completato"
fi

# ── Step 2: Flash kernel ────────────────────────────────
echo ""
echo "── STEP 2: Flash kernel NetHunter 4.19 ──"

if [ ! -f "$KERNEL_IMAGE" ]; then
    warn "Kernel image non trovata: $KERNEL_IMAGE"
    warn "Esegui prima: bash build_nethunter_4.19.sh"
    warn "Salto flash kernel."
else
    KERNEL_SIZE=$(ls -lh "$KERNEL_IMAGE" | awk '{print $5}')
    info "Kernel: $KERNEL_IMAGE ($KERNEL_SIZE)"
    info "Push kernel sul device..."
    $ADB push "$KERNEL_IMAGE" /data/local/tmp/new-kernel.img

    info "Swap kernel via magiskboot..."
    $ADB shell "su -c '
        set -e
        cd /data/local/tmp
        MAGISKBOOT=/data/adb/magisk/magiskboot
        echo \"[1/4] Dump boot partition...\"
        dd if=/dev/block/bootdevice/by-name/boot of=boot_backup.img bs=512 2>/dev/null
        echo \"[2/4] Unpack...\"
        \$MAGISKBOOT unpack boot_backup.img
        echo \"[3/4] Replace kernel...\"
        cp new-kernel.img kernel
        echo \"[4/4] Repack + flash...\"
        \$MAGISKBOOT repack boot_backup.img new-boot.img
        dd if=new-boot.img of=/dev/block/bootdevice/by-name/boot bs=512 2>/dev/null
        echo FLASH_OK
    '"
    ok "Kernel flashato con successo"

    echo ""
    warn "Il device si riavvierà. Verifica: adb shell uname -r"
    read -rp "Riavviare ora? [s/N] " CONFIRM
    if [[ "$CONFIRM" =~ ^[sS]$ ]]; then
        $ADB reboot
        ok "Reboot in corso..."
    else
        warn "Riavvia manualmente quando pronto."
    fi
fi

echo ""
echo "=================================================="
echo "  RESTORE COMPLETATO"
echo "  Prossimi step:"
echo "  1. Verifica boot: adb shell uname -r"
echo "  2. Test WiFi monitor: adb shell su -c 'iwconfig'"
echo "  3. Test TP-Link AR9271: collega OTG e controlla dmesg"
echo "=================================================="
