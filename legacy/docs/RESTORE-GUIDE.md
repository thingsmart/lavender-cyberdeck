# NetHunter Lavender — Restore Guide
# Xiaomi Redmi Note 7 (lavender) — Setup Completo Documentato
# Ultima verifica: 2026-04-18

## Stato verificato (setup funzionante)

| Componente | Versione | Stato |
|---|---|---|
| Device | Xiaomi Redmi Note 7 (lavender, SDM660) | — |
| ROM | LineageOS 17.1 kek-unofficial (Android 10) | ✓ |
| Recovery | OrangeFox R11.1 | ✓ |
| Root | Magisk 30.7 | ✓ |
| NetHunter | 2024.1 generic arm64 | ✓ |
| Chroot Kali | arm64, montato automaticamente | ✓ |
| Kernel attuale | 4.4.302-OrangeFox-lavender-LOS20+ | ✓ (base) |
| Kernel target | 4.19.x con ath9k_htc + mac80211 | in build |

---

## Prerequisiti (sul Mac)

- macOS con Homebrew
- Android Platform Tools: `brew install android-platform-tools`
- Docker Desktop (per build kernel)
- ADB abilitato sul device + USB Debugging

---

## Parte 1: Flash ROM base

### File necessari (già nel repo)

```
ROM/lineage-kek-17.1-*.zip          # ROM LineageOS 17.1
Setup/OrangeFox-R11.1-*.zip         # Recovery OrangeFox
nethunter-2024.1-*.zip              # NetHunter installer + kalifs
Magisk-v25.2.apk                    # Magisk
```

### Procedura

```bash
# 1. Sblocco bootloader (una volta sola)
adb reboot bootloader
fastboot oem unlock

# 2. Flash OrangeFox recovery
fastboot flash recovery Setup/OrangeFox-R11.1-lavender.img
fastboot reboot recovery

# 3. Da OrangeFox: Wipe → Format Data (digita "yes")
# 4. Da OrangeFox: Install → ROM/lineage-kek-17.1-*.zip → Flash
# 5. NON riavviare ancora

# 6. Flash Magisk (patch boot in OrangeFox)
# In OrangeFox: Install → Setup/Magisk-v25.2.apk → Flash
# oppure via ADB:
adb push Setup/Magisk-v25.2.apk /sdcard/
# Poi da OrangeFox: Install → Magisk-v25.2.apk

# 7. Reboot System
```

---

## Parte 2: NetHunter Installation

```bash
# Il device deve essere avviato in Android con ADB abilitato
adb connect 192.168.1.50:5555    # WiFi ADB (se disponibile)

# Push e flash NetHunter
adb push nethunter-2024.1-generic-arm64-kalifs-full.zip /sdcard/
# Riavvia in recovery: adb reboot recovery
# Da OrangeFox: Install → nethunter-2024.1-*.zip → Flash
# Reboot System

# Apri la NetHunter App → avvia chroot (preme Start Kali)
```

---

## Parte 3: Fix Chroot apt (post-install)

Problema comune: `cron-daemon-common` rimane in stato `config-files` e blocca apt.

```bash
# Verifica se il chroot è montato (la app NetHunter deve essere aperta)
adb shell "su -c 'grep nhsystem /proc/mounts | wc -l'"
# Deve essere >= 6

# Copia lo script di fix e lancia
adb push scripts/fix_chroot_apt.sh /data/local/tmp/fix_chroot_apt.sh
adb shell "su -c '
  /system/xbin/busybox_nh mount -o remount,suid /data
  chmod +x /data/local/tmp/fix_chroot_apt.sh
  /system/xbin/busybox_nh chroot /data/local/nhsystem/kali-arm64 /bin/bash /tmp/fix_chroot_apt.sh
'"
```

Contenuto di `scripts/fix_chroot_apt.sh` (già nel repo):

```bash
#!/bin/bash
export HOME=/root
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export DEBIAN_FRONTEND=noninteractive
export LANG=C.UTF-8
dpkg --purge --force-all cron-daemon-common 2>&1 || true
dpkg --configure -a 2>&1
apt-get -y --fix-broken install 2>&1
apt-get update 2>&1 | tail -5
apt-get -y upgrade 2>&1
echo "APT FIX DONE"
```

---

## Parte 4: Kernel con ath9k_htc (TP-Link TL-WN722N v1)

Il kernel stock 4.4.302 NON ha mac80211 — nessun driver WiFi USB funziona.
Serve un kernel custom con:
- `CONFIG_MAC80211=y`
- `CONFIG_ATH9K_HTC=y` (AR9271 = TP-Link TL-WN722N v1)
- `CONFIG_CFG80211_WEXT=y` (iwconfig / airmon-ng)
- `CONFIG_BT_BNEP=y` + `CONFIG_BT_HIDP=y` (attacchi BT)
- `CONFIG_MODULES=y` (caricamento moduli dinamico)

### Build kernel (Docker, ~40 min)

```bash
cd /path/to/repo
bash build_nethunter_4.19.sh
# Output: out-los20/nethunter-4.19-lavender-ath9k-YYYYMMDD.zip
```

### Flash kernel via magiskboot (NON usare AnyKernel3 su questo device)

**IMPORTANTE**: AnyKernel3 fallisce su questo setup (SAR, ramdisk_size=0).
Usare sempre magiskboot per swappare il kernel.

```bash
# 1. Push nuovo kernel Image.gz-dtb
adb push out-los20/arch/arm64/boot/Image.gz-dtb /data/local/tmp/new-kernel.img

# 2. Swap kernel con magiskboot
adb shell "su -c '
  cd /data/local/tmp
  MAGISKBOOT=/data/adb/magisk/magiskboot
  dd if=/dev/block/bootdevice/by-name/boot of=boot_current.img bs=512
  \$MAGISKBOOT unpack boot_current.img
  cp new-kernel.img kernel
  \$MAGISKBOOT repack boot_current.img new-boot.img
  dd if=new-boot.img of=/dev/block/bootdevice/by-name/boot bs=512
  echo FLASH_OK
'"

# 3. Reboot
adb reboot

# 4. Verifica
adb shell "uname -r"   # deve mostrare 4.19.x
```

---

## Parte 5: Script restore automatico

Vedi `scripts/auto_restore.sh` — esegue i passi 3 e 4 in automatico via ADB.

---

## Note importanti (lezioni apprese)

| Problema | Causa | Fix |
|---|---|---|
| AnyKernel3 "No ramdisk" | Device SAR, ramdisk_size=0 | Usa magiskboot invece |
| Team420 4.4.241 → bootloop | Incompatibile con LOS 17.1 kek | Usa solo kernel 4.19 custom |
| cron-daemon-common blocca apt | dpkg in config-files state | `dpkg --purge --force-all` |
| chroot non accessibile | /data montato senza suid | `busybox_nh mount -o remount,suid /data` prima di chroot |
| lsmod vuoto | Kernel monolitico (no CONFIG_MODULES) | Kernel 4.19 con CONFIG_MODULES=y |
| TP-Link AR9271 non rilevata | No mac80211 nel kernel | Kernel 4.19 con CONFIG_ATH9K_HTC=y |

## Partizioni boot

```
/dev/block/bootdevice/by-name/boot   — kernel (NO slot A/B)
/dev/block/mmcblk0p66                — /data
/dev/block/mmcblk0p64                — /vendor
```

## Connessione ADB

```bash
# USB
adb devices   # device appare come serial es. REDACTED

# WiFi (dopo aver abilitato ADB wireless in Developer Options)
adb connect 192.168.1.50:5555
```
