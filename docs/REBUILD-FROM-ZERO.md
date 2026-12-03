# Da telefono vuoto a NetHunter funzionante — Redmi Note 7 (lavender)

Procedura completa e verificata (dicembre 2026) per riportare il telefono allo stato di laboratorio:
crDroid 14 + Magisk + kernel 4.19 NetHunter + NetHunter 2026.3 + moduli ath9k_htc/btusb.
Arrivo atteso: `scripts/verify_wifi_bt.sh` con **0 FAIL**.

Tempo: ~1 ora di build (solo la prima volta) + ~45 minuti sul telefono.

> Cancella tutto quello che c'è sul telefono. Bootloader già sbloccato (Mi Unlock).

---

## 0. Cosa serve

| Cosa | Dove | Note |
|---|---|---|
| crDroid 14 v10.11 | `ROM/crDroidAndroid-14.0-20241213-lavender-v10.11.zip` | ROM nativa 4.19, Android 14. **Non** crDroid 13 (kernel 4.4) |
| OrangeFox R12.0 kernel_419 | `Setup/OrangeFox-R12.0_kernel_419-lavender.zip` | le R11.1 non vedono la partizione `super` |
| Magisk (APK) | ultima versione da GitHub (verificata: 31.1) | |
| NetHunter 2026.3 generic arm64 full | `Setup/kali-nethunter-2026.3-generic-arm64-full.zip` | contiene app, chroot Kali, KeX |
| Mac | Docker Desktop, `adb`/`fastboot` (`brew install android-platform-tools`) | |
| Hardware di prova | TL-WN722N v1 (AR9271), dongle BT USB, adattatore OTG | |

Copia i file su una **microSD** (cartella `nh-lab/`): dopo il Format Data la memoria interna è vuota.

## 1. Build sul Mac (in parallelo ai passi 2–4)

```bash
open -a Docker                 # attendi che il daemon sia pronto
./build_nethunter_4.19.sh      # base pix106 @ commit fisso + patches/kernel, in volumi Docker
./build_ath9k_module.sh        # → out-los20/nethunter-kernel-modules-<release>.zip
cat out-los20/BUILD_INFO.txt   # provenienza: base, patch, sha256 dell'Image
```
Senza la cartella `Kernel/kernel-lavender-4.19` lo script scarica la base da GitHub (`KERNEL_SOURCE=upstream`).

## 2. Recovery OrangeFox

1. Telefono spento → **Vol Giù + Power** → fastboot.
2. Estrai `recovery.img` dallo zip OrangeFox e: `fastboot flash recovery recovery.img`
3. Subito **Vol Su + Power** (tieni premuto fino al logo) → OrangeFox.
   Se riparte Android, MIUI/la ROM può sovrascrivere la recovery: ripeti.

## 3. ROM crDroid 14

In OrangeFox:
1. **Install** → `nh-lab/crDroidAndroid-14.0-…-v10.11.zip` → swipe.
2. **Wipe → Format Data** → scrivi `yes`. *Obbligatorio*: senza, bootloop (i dati cifrati della ROM precedente).
3. **Reboot → System**. Primo avvio 2–3 minuti.
4. Setup iniziale **senza PIN/password** (così /data non viene legato a una credenziale).
5. Impostazioni → Info → tocca 7 volte *Numero build* → Opzioni sviluppatore → **Debug USB** on.

Se l'install fallisce con `unsparse super_empty.img`: la recovery non vede `super` → stai usando una OrangeFox vecchia.

## 4. Root con Magisk

OrangeFox non decifra /data di Android 14, quindi Magisk si installa dall'app:
```bash
adb install Magisk-v31.1.apk
unzip -o -j ROM/crDroidAndroid-14.0-20241213-lavender-v10.11.zip boot.img -d "$TMPDIR"   # boot della ROM
adb push "$TMPDIR/boot.img" /sdcard/Download/boot.img
```

1. App Magisk → **Installa** → *Seleziona e patcha un file* → `Download/boot.img`.
2. `adb pull /sdcard/Download/magisk_patched-*.img backups/boot_crdroid14_magisk.img`
3. `adb reboot bootloader` → `fastboot flash boot backups/boot_crdroid14_magisk.img` → `fastboot reboot`
4. Magisk → Superuser: quando serve, **concedi Shell** (`adb shell su -c id` deve dare `uid=0`).
   Su questo telefono il popup di Magisk spesso non compare: i permessi si concedono da *Magisk → Superuser*.

## 5. Kernel NetHunter

```bash
DRY_RUN=1 ./flash_nethunter.sh     # facoltativo: crea l'immagine senza scrivere
./flash_nethunter.sh               # backup boot (telefono + backups/), swap kernel, riavvio, verifica
```
Lo script controlla: device `lavender`, root, sha256 del kernel dentro l'immagine, avvio completato, `uname -r`.
Per provare senza scrivere: `fastboot boot backups/new-boot_<stamp>.img`.

## 6. NetHunter

```bash
adb push Setup/kali-nethunter-2026.3-generic-arm64-full.zip /sdcard/Download/nh.zip
adb shell su -c 'magisk --install-module /sdcard/Download/nh.zip'
```
L'installer può uscire con **255** dopo aver estratto il chroot: è noto, i passi successivi sono comunque eseguiti
(controlla che esista `/data/local/nhsystem/kali-arm64/usr/bin/apt`). Riavvia.

1. Apri **NetHunter** e **NetHunter Terminal**; in *Magisk → Superuser* abilita entrambi.
2. NetHunter → **Kali Chroot Manager** → *Start*. (L'app imposta SELinux Permissive: decisione accettata.)

## 7. Moduli ath9k_htc + btusb e firmware

```bash
adb push out-los20/nethunter-kernel-modules-$(cat out-los20/include/config/kernel.release).zip /sdcard/Download/nkm.zip
adb shell su -c 'magisk --install-module /sdcard/Download/nkm.zip'
adb reboot
```
Al boot `service.sh` carica i moduli e libera `hid.usb0` per USB Arsenal; log in `/data/local/tmp/nethunter-kernel-modules.log`.
**Ogni nuovo kernel richiede di rifare questo passo** (i moduli si caricano solo se `kernel.release` coincide).

## 8. Verifica

Collega TL-WN722N e dongle BT con l'OTG (se non vengono visti: riavvia con le periferiche collegate), poi:
```bash
scripts/verify_wifi_bt.sh            # controlli passivi
scripts/verify_wifi_bt.sh --inject   # + test di iniezione (trasmette: solo nel tuo laboratorio)
```
Atteso: 0 FAIL. Le SKIP indicano hardware non collegato o opzioni non richieste.

## 9. Dopo

- **Non applicare gli OTA di crDroid**: rimettono il kernel della ROM (si perde WiFi USB/HID/BT). Se succede: ripeti i passi 4, 5 e 7.
- Backup utili in `backups/` (Mac): boot della ROM originale, boot con Magisk, boot col nostro kernel.
- Runbook: [`RUNBOOK-WIFI.md`](RUNBOOK-WIFI.md), [`RUNBOOK-BT-HID.md`](RUNBOOK-BT-HID.md).
