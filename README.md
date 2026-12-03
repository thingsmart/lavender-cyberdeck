# lavender-cyberdeck

**Un cyberdeck tascabile: Kali NetHunter al massimo su un Xiaomi Redmi Note 7 "stanco".**

Questo è il punto d'arrivo di un percorso partito anni fa con la guida divulgativa di SysKrackLab,
[*Guida all'installazione di Kali NetHunter su Android*](https://syskracklab.cc/guida-all-installazione-di-kali-nethunter-su-android/).
Qui il telefono non si limita a ospitare il chroot Kali: kernel ricompilato, adattatori esterni e verifiche automatiche
ne fanno un kit portatile di laboratorio. È un regalo alla community: prendilo, rifallo, portalo oltre (vedi [Oltre questo punto](#131-oltre-questo-punto)).

Port di **Kali NetHunter** sullo Xiaomi Redmi Note 7 (codename **lavender**, SoC Snapdragon 660 / SDM660, ARM64): kernel custom 4.19 con supporto a monitor mode e packet injection su adattatori WiFi USB esterni, attacchi HID (BadUSB / DuckyScript) e attacchi Bluetooth (BadBT, BNEP, HIDP, RFCOMM), più tutti gli script per compilarlo, flasharlo e verificarlo.

> **Uso esclusivamente didattico e di laboratorio.** Il dispositivo è dedicato al pentesting, non è un telefono di uso quotidiano. Usa questi strumenti solo su reti e dispositivi tuoi o per cui hai un'autorizzazione scritta. Flashare kernel custom può rendere il dispositivo non avviabile: tieni sempre un backup della partizione `boot` (vedi [Flash e ripristino](#7-flash-del-kernel-e-ripristino)).

---

## Indice

1. [Scopo del progetto](#1-scopo-del-progetto)
2. [Stato attuale](#2-stato-attuale)
3. [Architettura](#3-architettura)
4. [Struttura del repository](#4-struttura-del-repository)
5. [Requisiti](#5-requisiti)
6. [Quick start](#6-quick-start)
7. [Flash del kernel e ripristino](#7-flash-del-kernel-e-ripristino)
8. [Pipeline di build in dettaglio](#8-pipeline-di-build-in-dettaglio)
9. [Personalizzazione](#9-personalizzazione)
10. [Moduli kernel e firmware sul device](#10-moduli-kernel-e-firmware-sul-device)
11. [Verifica degli attack vector](#11-verifica-degli-attack-vector)
12. [Troubleshooting e lezioni apprese](#12-troubleshooting-e-lezioni-apprese)
13. [Rischi e questioni aperte](#13-rischi-e-questioni-aperte)
14. [Pianificazione del lavoro (`.planning/`)](#14-pianificazione-del-lavoro-planning)
15. [Fork e replica su un altro setup](#15-fork-e-replica-su-un-altro-setup)
16. [Decisioni chiave](#16-decisioni-chiave)
17. [Licenze e attribuzioni](#17-licenze-e-attribuzioni)
18. [Ringraziamenti](#18-ringraziamenti)

---

## 1. Scopo del progetto

**Obiettivo:** ogni attack vector di NetHunter deve funzionare subito dopo il flash. *Un tool di attacco rotto è peggio di nessun tool.*

| Attack vector | Cosa serve nel kernel | Hardware |
|---|---|---|
| WiFi monitor mode + packet injection | `MAC80211`, `CFG80211_WEXT`, driver USB (`ATH9K_HTC`) | Adattatore USB via OTG: TP-Link TL-WN722N **v1** (Atheros AR9271, `0cf3:9271`) |
| HID (tastiera emulata, DuckyScript) | `USB_CONFIGFS_F_HID` | Cavo USB verso il PC bersaglio |
| Bluetooth (scan, BadBT, PAN) | `BT_BNEP`, `BT_HIDP`, `BT_RFCOMM` | Bluetooth interno |
| Chroot Kali | `NFS_FS`, namespace standard | — |

Il WiFi interno (Qualcomm ATH10K) ha un bug noto: sotto carico di injection il `remoteproc` crasha e serve un riavvio completo. Per questo **gli strumenti WiFi principali sono adattatori USB esterni**.

---

## 2. Stato attuale

*Aggiornato al 1° dicembre 2026.*

| Componente | Stato |
|---|---|
| ROM base | **crDroid 14 v10.11** (Android 14, LineageOS 21 based, partizioni dinamiche retrofit), dal 1° dicembre 2026. Prima: LineageOS 17.1 (Android 10), abbandonata (vedi §13) |
| Recovery | **OrangeFox R12.0 `kernel_419`** (per ROM A13-16 dinamiche con kernel 4.19; legge la FBE di Android 14) |
| Root | Magisk **31.1** (boot patchato dall'app, poi kernel sostituito con magiskboot: il ramdisk Magisk resta) |
| NetHunter | **2026.3 generic arm64 full**, installato come modulo Magisk (`magisk --install-module`); app, chroot Kali e BusyBox funzionanti. L'app va autorizzata a mano in *Magisk → Superuser* (il popup su questo telefono non compare) |
| Kernel in uso sul device | 4.4.302 stock, **senza** mac80211 / ath9k_htc / BNEP / HIDP |
| Kernel custom 4.19 | **Flashato e funzionante** (02-02): `4.19.325-cip124-st8-SouthWest-v3.18.2`, GCC 11, `Image.gz-dtb` 15 MB + 4 moduli ath9k. Root, SELinux Enforcing, WiFi interno, BT, gadget HID verificati |
| Script di flash (`flash_nethunter.sh`) | Pianificato (02-02) |
| Modulo Magisk moduli + firmware | **Installato** (02-03): `nethunter-kernel-modules`, ath9k_htc caricato al boot, firmware htc_9271. Test con l'adattatore da fare |
| HID (tastiera/mouse USB) | **Verificato** (1° dicembre 2026): USB Arsenal `adb,hid` → `/dev/hidg0` + `/dev/hidg1`, testo digitato correttamente su un Mac via lo stesso cavo di ADB |
| WiFi USB TL-WN722N v1 | **Verificato** dall'utente: `wlan2`, monitor mode e comandi OK |
| Bluetooth | **Verificato con dongle USB** (1° dicembre 2026): `btusb` (+bcm/rtl/intel) come moduli nel modulo Magisk, `hci0` UP, `hcitool scan` OK. Il dongle di prova Conwise CW6622 (`0e5e:6622`) è BT 2.x: **niente BLE** (`lescan` I/O error). Il BT interno (WCN3990) non è esposto come HCI a Kali |
| Script di verifica | **`scripts/verify_wifi_bt.sh`**: 0 FAIL |
| SELinux | **Permissive accettato** (1° dicembre 2026): lo imposta l'app NetHunter all'avvio del chroot; dispositivo dedicato all'attacco |

Risultato dei test sul kernel stock 4.4 (piano 01-03):

| Vector | Esito con kernel stock |
|---|---|
| WiFi monitor (ATH10K interno) | Parziale: funziona con `iw`, non con `airmon-ng` (manca WEXT) |
| WiFi USB TL-WN722N | Bloccato: `CONFIG_MAC80211` non impostato |
| HID | Il kernel lo supporta, manca il test fisico con cavo |
| Bluetooth | Bloccato: `BNEP` / `HIDP` non impostati |

---

## 3. Architettura

### 3.1 Visione d'insieme

```mermaid
flowchart LR
    subgraph HOST["Mac (host)"]
        SRC["patches/kernel/*.patch<br/>(base: pix106 SouthWest 4.19.325 @ commit fisso)"]
        FRAG["Config fragment NetHunter<br/>(dentro build_nethunter_4.19.sh)"]
        SCRIPT["build_nethunter_4.19.sh"]
    end

    subgraph DOCKER["Docker: nethunter-lavender-builder:22.04"]
        GCC["GCC 11 aarch64 + ccache"]
        MAKE["make lavender_defconfig<br/>+ merge_config + olddefconfig"]
        BUILD["make Image.gz-dtb<br/>make modules"]
    end

    subgraph OUT["out-los20/"]
        IMG["arch/arm64/boot/Image.gz-dtb"]
        KO["modules/lib/modules/&lt;release&gt;/<br/>ath9k_htc.ko, ath9k_hw.ko, ..."]
    end

    subgraph DEVICE["Redmi Note 7 (lavender)"]
        BOOT["partizione boot<br/>(magiskboot swap)"]
        MM["Modulo Magisk<br/>nethunter-kernel-modules"]
        NH["NetHunter app + chroot Kali"]
    end

    SCRIPT --> DOCKER
    SRC --> MAKE
    FRAG --> MAKE
    MAKE --> BUILD --> IMG & KO
    IMG -- "adb push + magiskboot" --> BOOT
    KO -- "insmod da service.sh" --> MM
    BOOT --> NH
    MM --> NH
```

### 3.2 Stack software sul device

```mermaid
flowchart TB
    A["Strumenti Kali nel chroot<br/>aircrack-ng, bettercap, bluez, hid-keyboard"]
    B["NetHunter app<br/>/data/local/nhsystem/kali-arm64"]
    C["Magisk 31.1<br/>root, sepolicy.rule, moduli"]
    D["crDroid 14 (Android 14, super retrofit)"]
    E["Kernel 4.19 NetHunter<br/>mac80211, cfg80211 wext, BNEP/HIDP, configfs HID"]
    F["Moduli .ko caricati al boot<br/>cfg80211 → mac80211 → ath → ath9k_common → ath9k_htc"]
    G["Firmware /vendor/firmware/htc_9271.fw"]
    H["Hardware: SDM660, BT interno, USB OTG → TL-WN722N v1"]

    A --> B --> C --> D --> E --> H
    F --> E
    G --> F
```

### 3.3 Perché queste scelte

- **Kernel 4.19 invece del 4.4 stock:** nel 4.4 di LOS 17.1 il sottosistema `mac80211` non c'è proprio, quindi nessun driver WiFi USB può funzionare. Il kernel Team-420 4.4 con patch NetHunter va in bootloop su questa build di LOS 17.1 e comunque non ha `ath9k_htc`.
- **Flash con magiskboot, non AnyKernel3:** lavender è un dispositivo *System-As-Root* con `ramdisk_size=0` nel `boot.img`. AnyKernel3 si interrompe con `No ramdisk found to unpack`.
- **ath9k_htc come moduli (`=m`)**, caricati da un modulo Magisk. Così il firmware si può installare prima del caricamento del driver, e i driver si possono aggiornare senza riflashare il kernel.
- **GCC 11 in Docker:** su macOS non serve un cross-compiler nativo e la build è riproducibile.

---

## 4. Struttura del repository

Legenda: **[git]** = versionato · **[locale]** = presente solo in locale, ignorato da `.gitignore` perché troppo grande o perché è output di build · **[legacy]** = vecchia pipeline (Android 10 / kernel 4.4), tenuta come riferimento.

```text
lavender-cyberdeck/
├── README.md                         [git]    questo documento
├── CLAUDE.md                         [git]    istruzioni per Claude Code (stack attuale, regole)
├── LICENSE, LICENSE-DOCS.md          [git]    MIT (codice), CC BY 4.0 (documentazione); patches/kernel GPL-2.0
├── .gitignore                        [git]
│
├── build_nethunter_4.19.sh           [git]    ★ build del kernel in Docker: base pix106 @ commit fisso + patches/kernel
├── build_ath9k_module.sh             [git]    ★ crea il modulo Magisk nethunter-kernel-modules (ath9k_htc, btusb, firmware)
├── flash_nethunter.sh                [git]    ★ flash del kernel via ADB + magiskboot (DRY_RUN=1 per provare)
├── patches/kernel/0001…0005-*.patch  [git]    ★ le nostre modifiche al kernel (git format-patch sulla base)
├── magisk-modules/nethunter-kernel-modules/  [git]  sorgenti del modulo Magisk (service.sh, module.prop)
├── docker/
│   ├── Dockerfile.builder            [git]    ★ immagine nethunter-lavender-builder:22.04 (GCC 11 + ccache)
│   └── Dockerfile.clang14            [git]    immagine Clang 14 della fase 01 (usata solo da legacy/)
│
├── scripts/
│   ├── verify_wifi_bt.sh             [git]    ★ verifica sul device di tutti i vettori (exit code = numero di FAIL)
│   └── fix_chroot_apt.sh             [git]    da eseguire DENTRO il chroot Kali: sistema dpkg/apt
│
├── out-los20/                        ARTEFATTI DELLA BUILD (esportati dai volumi Docker)
│   ├── .config                       [git]    config risultante (defconfig + fragment)
│   ├── BUILD_INFO.txt                [git]    provenienza: base, patch, toolchain, sha256 dell'Image
│   ├── .build/                       [locale] fragment e script generati per il container, firmware scaricato
│   ├── arch/arm64/boot/Image.gz-dtb  [locale] ← KERNEL DA FLASHARE
│   ├── modules/lib/modules/<rel>/    [locale] ← MODULI .ko
│   ├── Module.symvers, System.map, include/config/kernel.release  [locale]
│   ├── nethunter-kernel-modules-<rel>.zip  [locale] ← MODULO MAGISK
│   └── *.log                         [locale] log di build
│
├── docs/
│   ├── REBUILD-FROM-ZERO.md          [git]    ★ da telefono vuoto a 0 FAIL: OrangeFox → crDroid → Magisk → kernel → NetHunter → moduli
│   ├── RUNBOOK-WIFI.md               [git]    ★ comandi WiFi spiegati: monitor mode, airodump, handshake, PMKID, cracking, WPS, MANA
│   ├── ROM-KERNEL-HISTORY.md         [git]    ROM e kernel valutati, con il motivo di scelta o scarto
│   ├── RUNBOOK-BT-HID.md             [git]    ★ HID (USB Arsenal, hid-keyboard, DuckyScript) e Bluetooth (dongle, hcitool, BadBT)
│   ├── boot-logs/                    [git]    log pstore dei boot falliti, con la correzione di ciascuno
│   ├── KaliNH_LineagePorting_*.pdf   [git]    relazione tecnica (novembre 2025, era LOS 17.1)
│   └── report_content.txt            [git]    testo della relazione
│
├── .planning/                        [git]    pianificazione GSD (vedi §14)
│   ├── PROJECT.md, REQUIREMENTS.md, ROADMAP.md, STATE.md, config.json
│   ├── research/, codebase/
│   └── phases/01-kernel-foundation/, 02-nethunter-core/
│
├── legacy/                           [git]    era LOS 17.1 / kernel 4.4: build_kernel_phase4*.sh, build_in_docker_auto.sh,
│                                              script di fase 01, RESTORE-GUIDE LOS 17.1 (solo riferimento, non usati)
│
├── Kernel/
│   └── kernel-lavender-4.19/         [locale] repo git di lavoro (pix106 + nostri commit); la build ne prende solo gli oggetti git
│
├── ROM/                              [locale] crDroidAndroid-14.0-20241213-lavender-v10.11.zip
├── Setup/                            [locale] OrangeFox R12.0 kernel_419, NetHunter 2026.3, Magisk, firmware MIUI 12.5
└── backups/                          [locale] immagini boot: ROM originale, con Magisk, col nostro kernel
```

Volumi Docker (fuori dal Mac, filesystem case-sensitive): `nh-lavender-src` (checkout del kernel),
`nh-lavender-out` (albero oggetti `O=`), `nh-lavender-ccache`.

### 4.1 Gerarchia delle pipeline

```mermaid
flowchart TB
    U["github.com/pix106/…southwest-4.19<br/>@ 14aecc1db036"] --> S
    P["patches/kernel/*.patch"] --> S
    S["volume nh-lavender-src<br/>(git am)"] --> B["build_nethunter_4.19.sh<br/>Docker GCC 11 + ccache"]
    F["fragment NetHunter<br/>(nello script)"] --> B
    B --> O["volume nh-lavender-out"] --> E["out-los20/<br/>Image.gz-dtb, modules, BUILD_INFO"]
    E --> FL["flash_nethunter.sh<br/>(magiskboot)"]
    E --> M["build_ath9k_module.sh<br/>→ modulo Magisk"]
    FL & M --> V["scripts/verify_wifi_bt.sh"]
```

### 4.2 File grandi non presenti in git

Clonando il repository **non** ottieni ROM, NetHunter, Magisk e recovery. Il sorgente kernel **non serve**:
lo script lo scarica da GitHub (commit fisso) e applica `patches/kernel/`.

| Cosa | Dove va | Fonte |
|---|---|---|
| crDroid 14 v10.11 lavender | `ROM/` | crdroid.net / SourceForge (`crDroidAndroid-14.0-20241213-lavender-v10.11.zip`) |
| OrangeFox R12.0 kernel_419 | `Setup/` | orangefox.download, dispositivo lavender |
| NetHunter 2026.3 generic arm64 full | `Setup/` | kali.org/get-kali (NetHunter → generic arm64) |
| Magisk | — | github.com/topjohnwu/Magisk (APK) |

---

## 5. Requisiti

### Host (macOS; Linux funziona allo stesso modo)

| Strumento | Perché | Installazione |
|---|---|---|
| Docker Desktop | build del kernel | docker.com; avvialo con `open -a Docker` |
| ADB / fastboot | flash e test | `brew install android-platform-tools` |
| git | sorgenti | preinstallato / `brew install git` |
| ~25 GB liberi | sorgente + oggetti + cache | — |

Sorgente e file oggetto stanno nei volumi Docker: in `out-los20/` finiscono solo gli artefatti. Il vecchio albero oggetti in `out-los20/` (build precedenti al 3 dicembre 2026) si può cancellare.

### Device

- Xiaomi Redmi Note 7 **lavender** (non *violet* né la versione Pro), bootloader sbloccato.
- OrangeFox R12.0 kernel_419, crDroid 14, Magisk, NetHunter 2026.3 (procedura in [`docs/REBUILD-FROM-ZERO.md`](docs/REBUILD-FROM-ZERO.md)).
- Debug USB attivo; ADB via WiFi opzionale (`adb connect <ip>:5555`).
- Cavo / adattatore OTG e TP-Link TL-WN722N v1 per i test WiFi.

---

## 6. Quick start

```bash
# 1. Avvia Docker Desktop, poi compila: scarica la base, applica le patch, compila (~40-60 min la prima volta)
./build_nethunter_4.19.sh
./build_ath9k_module.sh

# 2. Output
cat out-los20/BUILD_INFO.txt
ls -lh out-los20/arch/arm64/boot/Image.gz-dtb out-los20/nethunter-kernel-modules-*.zip

# 3. Flash: sezione 7 (magiskboot, MAI AnyKernel3). Telefono vuoto: docs/REBUILD-FROM-ZERO.md
```

Comandi utili:

```bash
CLEAN=1 ./build_nethunter_4.19.sh          # build completamente pulita (svuota il volume nh-lavender-out)
KERNEL_SOURCE=upstream ./build_nethunter_4.19.sh   # base da GitHub anche se esiste Kernel/kernel-lavender-4.19
RESET_SRC=1 ./build_nethunter_4.19.sh      # ricrea da zero il checkout nel volume nh-lavender-src
JOBS=4 ./build_nethunter_4.19.sh           # limita i job paralleli (es. Mac con poca RAM)
REBUILD_IMAGE=1 ./build_nethunter_4.19.sh  # ricrea l'immagine Docker
docker logs -f nh419-lavender-build        # segui una build in corso da un altro terminale
docker volume rm nh-lavender-ccache        # svuota la cache di compilazione
```

---

## 7. Flash del kernel e ripristino

### 7.1 Sequenza

```mermaid
sequenceDiagram
    autonumber
    participant Mac
    participant Dev as Device (Android, root)
    participant Boot as partizione boot

    Mac->>Dev: adb push Image.gz-dtb /data/local/tmp/
    Dev->>Boot: dd → boot_backup.img (BACKUP)
    Mac->>Mac: adb pull boot_backup.img (copia sul Mac)
    Dev->>Dev: magiskboot unpack boot_backup.img
    Dev->>Dev: cp Image.gz-dtb kernel
    Dev->>Dev: magiskboot repack boot_backup.img new-boot.img
    Dev->>Boot: dd if=new-boot.img
    Mac->>Dev: adb reboot
    Mac->>Dev: adb shell uname -r  (atteso 4.19.325-…)
    alt bootloop
        Note over Dev,Boot: OrangeFox ripristina in automatico il boot stock,<br/>oppure: fastboot flash boot boot_backup.img
    end
```

### 7.2 Comandi manuali

Finché non c'è `flash_nethunter.sh` (piano 02-02), la procedura è questa:

```bash
adb push out-los20/arch/arm64/boot/Image.gz-dtb /data/local/tmp/
adb shell su -c '
  set -e
  cd /data/local/tmp
  dd if=/dev/block/bootdevice/by-name/boot of=boot_backup.img bs=512
  /data/adb/magisk/magiskboot unpack boot_backup.img
  cp Image.gz-dtb kernel
  /data/adb/magisk/magiskboot repack boot_backup.img new-boot.img
  dd if=new-boot.img of=/dev/block/bootdevice/by-name/boot bs=512
'
adb pull /data/local/tmp/boot_backup.img ./boot_backup_$(date +%Y%m%d).img   # conservalo!
adb reboot
adb wait-for-device && adb shell uname -r
```

- Partizione boot: `/dev/block/bootdevice/by-name/boot`. **Non ci sono slot A/B.**
- magiskboot sistema anche il checksum dell'header, quindi non serve patchare vbmeta.

### 7.3 Ripristino

| Situazione | Azione |
|---|---|
| Bootloop dopo il flash | OrangeFox di solito rimette il boot stock da solo. Altrimenti: `fastboot flash boot boot_backup_AAAAMMGG.img` |
| Device da reinstallare da zero | [`docs/REBUILD-FROM-ZERO.md`](docs/REBUILD-FROM-ZERO.md) (OrangeFox → crDroid → Magisk → kernel → NetHunter → moduli) |
| apt rotto nel chroot | `scripts/fix_chroot_apt.sh` (istruzioni nell'intestazione dello script) |

---

## 8. Pipeline di build in dettaglio

### 8.1 Flusso di `build_nethunter_4.19.sh`

```mermaid
flowchart TD
    S([avvio]) --> C1{"patches/kernel/*.patch presenti?"}
    C1 -- no --> X1[/"ERRORE: patch mancanti"/]
    C1 -- sì --> C2{"Docker daemon attivo?"}
    C2 -- no --> X2[/"ERRORE: open -a Docker"/]
    C2 -- sì --> C3{"Container nh419-lavender-build<br/>già in esecuzione?"}
    C3 -- sì --> X3[/"ERRORE: build già in corso"/]
    C3 -- no --> I{"Immagine builder presente?<br/>(o REBUILD_IMAGE=1)"}
    I -- no --> IB["docker build Dockerfile.builder"] --> G
    I -- sì --> G["Genera out-los20/.build/<br/>nethunter.config + docker_build.sh"]
    G --> R["docker run --name nh419-lavender-build<br/>-v progetto:/work, volumi src / out / ccache"]
    R --> SR{"Base commit nel volume src?"}
    SR -- no --> FE["git fetch --depth 1 della base<br/>(repo locale o GitHub)"] --> PA
    SR -- sì --> PA{"Patch cambiate?<br/>(stamp sha256)"}
    PA -- sì --> AM["checkout base + git am patches"] --> K1
    PA -- no --> K1{"CLEAN=1?"}
    K1 -- sì --> MP["svuota /out"] --> K2
    K1 -- no --> K2["make lavender_defconfig<br/>merge_config.sh fragment<br/>make olddefconfig"]
    K2 --> V{"Config critiche OK?<br/>ATH9K_HTC=m, BNEP/HIDP=y,<br/>CC_WERROR=n, ..."}
    V -- no --> X4[/"ERRORE prima di compilare"/]
    V -- sì --> B1["make Image.gz-dtb"]
    B1 --> V2{"Image.gz-dtb esiste?"}
    V2 -- no --> X5[/"ERRORE: vedi kernel_build.log"/]
    V2 -- sì --> B2["make modules + modules_install"]
    B2 --> V3{"ath9k_htc / ath9k_hw /<br/>ath9k_common / ath .ko presenti?"}
    V3 -- no --> X6[/"ERRORE: moduli mancanti"/]
    V3 -- sì --> EX["esporta artefatti in out-los20/<br/>+ BUILD_INFO.txt"] --> OK([BUILD COMPLETE])
```

Lo script usa `set -euo pipefail` sia sul Mac sia nel container: qualunque errore, anche dentro `make … | tee`, interrompe la build con exit code diverso da 0.

### 8.2 Nomi fissi Docker

| Risorsa | Nome | Note |
|---|---|---|
| Immagine | `nethunter-lavender-builder:22.04` | creata da `docker/Dockerfile.builder` la prima volta |
| Container | `nh419-lavender-build` | `--rm`; il nome fisso impedisce due build parallele |
| Volume sorgente | `nh-lavender-src` | `/src/kernel`: base + patch (branch `lavender-nethunter`) |
| Volume oggetti | `nh-lavender-out` | `/out`: albero `O=` per le build incrementali |
| Volume ccache | `nh-lavender-ccache` | montato su `/ccache`, max 10 GB; rende veloci anche le build `CLEAN=1` |

**Perché i volumi:** nel kernel esistono file che differiscono solo per maiuscole/minuscole (`xt_TCPMSS.c` / `xt_tcpmss.c`, `ipt_TTL.h` / `ipt_ttl.h`, …). Sul filesystem del Mac (APFS case-insensitive) uno dei due si perde: le prime build avevano dovuto disattivare i target netfilter `TCPMSS`, `DSCP`, `HL`, `TTL`. Nei volumi (ext4 nella VM di Docker) il sorgente è integro e quei target sono di nuovo attivi.

### 8.3 Toolchain

- `CC="ccache aarch64-linux-gnu-gcc"` (GCC 11) e `CROSS_COMPILE_ARM32=arm-linux-gnueabihf-` per il vDSO a 32 bit.
- Sono passati **sulla riga di comando di `make`**: il Makefile del kernel ignora `CC` esportato nell'ambiente.
- `lavender_defconfig` è pensato per Clang e attiva `CONFIG_CC_WERROR=y`. Con GCC ogni warning nuovo diventerebbe un errore, quindi il fragment lo disattiva.

### 8.4 File generati e log

| File | Contenuto |
|---|---|
| `out-los20/BUILD_INFO.txt` | provenienza: commit base, elenco patch, hash del fragment, toolchain, sha256 dell'Image |
| `out-los20/.config` | config finale, da confrontare con il fragment |
| `out-los20/.build/nethunter.config` | fragment usato nell'ultima build |
| `out-los20/nh419_docker_build.log` | log completo (output del container) |
| `out-los20/kernel_build.log` / `modules_build.log` | log di `make` per immagine e moduli |
| `out-los20/include/config/kernel.release` | stringa di versione, che deve coincidere con `uname -r` e con la directory dei moduli |

---

## 9. Personalizzazione

### 9.1 Cambiare le opzioni del kernel

Il **config fragment** è dentro `build_nethunter_4.19.sh`, nell'heredoc `NHCONFIG`, e viene applicato sopra `lavender_defconfig`.

1. Aggiungi o modifica le righe `CONFIG_…=y|m` oppure `# CONFIG_… is not set`.
2. Se l'opzione è indispensabile, aggiungi una riga `check SIMBOLO valore` nel blocco di verifica (passo 3/5).
3. Rilancia `./build_nethunter_4.19.sh`: la build incrementale ricompila solo quello che dipende dai simboli cambiati.
4. Controlla il risultato: `grep CONFIG_TUO_SIMBOLO out-los20/.config`.

Se un simbolo sparisce dopo `olddefconfig`, di solito manca una dipendenza: guarda `depends on` / `select` nel `Kconfig` del driver. Per esempio `ATH9K_HTC` richiede `WLAN_VENDOR_ATH=y`, `USB` e `MAC80211`.

### 9.2 Aggiungere un altro adattatore WiFi USB

| Adattatore | Chipset | Opzioni / sorgente |
|---|---|---|
| TL-WN722N v1 | AR9271 | `CONFIG_ATH9K_HTC=m` (già incluso) + firmware `htc_9271.fw` |
| TL-WN722N v2/v3 | RTL8188EUS | driver esterno aircrack-ng `rtl8188eus`: fase 03 |
| Alfa AWUS036ACH | RTL8812AU | driver esterno `rtl8812au`: requisito v2 (WIFI-05) |
| Ralink/MediaTek | RT2800 / MT7601U | `CONFIG_RT2800USB=m`, `CONFIG_MT7601U=m` (in-tree) |

I driver in-tree si attivano dal fragment. Quelli esterni (Realtek aircrack-ng) vanno compilati come moduli out-of-tree contro `out-los20/`, ad esempio con `make -C /src/kernel O=/out M=/percorso/driver modules` dentro lo stesso container (volumi `nh-lavender-src` e `nh-lavender-out`).

### 9.3 Usare Clang invece di GCC

Il kernel SouthWest nasce per Clang, e la fase 01-02 l'ha già compilato con Clang 14 (config stock). L'immagine builder contiene già `clang-14` / `lld-14`. Per provarlo, in `docker_build.sh` sostituisci `MAKE_ARGS` con:

```bash
CC=clang-14 LD=ld.lld-14 AR=llvm-ar-14 NM=llvm-nm-14 OBJCOPY=llvm-objcopy-14 \
OBJDUMP=llvm-objdump-14 STRIP=llvm-strip-14 CLANG_TRIPLE=aarch64-linux-gnu- \
HOSTCC=clang-14
```

Poi fai una build `CLEAN=1`, perché cambiare compilatore cambia la config (`CC_IS_CLANG`). Con Clang puoi lasciare `CC_WERROR` com'è nel defconfig.

### 9.4 Altre variabili

| Variabile | Default | Effetto |
|---|---|---|
| `CLEAN` | `0` | `1` = svuota il volume degli oggetti prima della build |
| `KERNEL_SOURCE` | `auto` | `local` = base presa dagli oggetti git di `Kernel/kernel-lavender-4.19`; `upstream` = da GitHub; `auto` = local se la cartella esiste |
| `RESET_SRC` | `0` | `1` = ricrea il checkout nel volume sorgente |
| `JOBS` | `nproc` nel container | numero di job paralleli di `make` |
| `REBUILD_IMAGE` | `0` | `1` = ricrea `nethunter-lavender-builder:22.04` |

La memoria di Docker Desktop si imposta in *Settings → Resources*. Con 8 GB e 8 job non ci sono problemi. Se vedi `Killed` nei log, abbassa `JOBS`.

---

## 10. Moduli kernel e firmware sul device

*Pianificato nel piano 02-03 (decisioni D-05…D-10 in `.planning/phases/02-nethunter-core/02-CONTEXT.md`).*

Modulo Magisk `nethunter-kernel-modules`:

```text
nethunter-kernel-modules/
├── module.prop
├── service.sh          # late-start: copia firmware → insmod nell'ordine giusto
├── sepolicy.rule       # eccezioni SELinux (enforcing resta attivo)
└── system/vendor/
    ├── lib/modules/    # ath.ko, ath9k_hw.ko, ath9k_common.ko, ath9k_htc.ko
    └── firmware/       # htc_9271.fw, htc_7010.fw (presi dal chroot: linux-firmware)
```

```mermaid
flowchart LR
    FW["firmware in /vendor/firmware"] --> M1["insmod ath.ko"] --> M2["ath9k_hw.ko"] --> M3["ath9k_common.ko"] --> M4["ath9k_htc.ko"] --> U["plug TL-WN722N → wlan2"]
```

`cfg80211` e `mac80211` sono compilati nel kernel (`=y`), quindi non vanno caricati. **I moduli si caricano solo sul kernel con cui sono stati compilati** (vermagic + `MODVERSIONS`): dopo ogni nuova build del kernel aggiorna anche il modulo Magisk.

---

## 11. Verifica degli attack vector

Verifica automatica (dal Mac, telefono collegato via ADB):

```bash
scripts/verify_wifi_bt.sh               # controlli passivi
scripts/verify_wifi_bt.sh --inject      # + test di injection (trasmette: solo sul tuo AP)
scripts/verify_wifi_bt.sh --bt-scan     # + scansione Bluetooth
```

Comandi manuali (criteri della fase 02, D-13; l'adattatore USB è `wlan2`):

```bash
# Kernel
adb shell uname -r                                   # 4.19.325-…
adb shell su -c 'zcat /proc/config.gz | grep -E "MAC80211=|ATH9K_HTC=|BT_BNEP=|BT_HIDP="'

# 1. WiFi USB (TL-WN722N v1 via OTG)
adb shell su -c 'lsmod | grep ath9k; dmesg | grep -i ar9271'
# nel chroot Kali:
airmon-ng start wlan2 && iwconfig wlan2mon           # Mode:Monitor (wlan0/wlan1/p2p0 = WiFi interno)
aireplay-ng -9 wlan2mon                              # test injection

# 2. HID (cavo USB verso il PC bersaglio)
adb shell ls -l /dev/hidg0
echo "hello" | hid-keyboard /dev/hidg0 keyboard

# 3. Bluetooth (nel chroot)
hcitool dev                                          # deve mostrare hci0
hcitool scan
```

---

## 12. Troubleshooting e lezioni apprese

| Sintomo | Causa | Soluzione |
|---|---|---|
| `No ramdisk found to unpack. Aborting...` | AnyKernel3 su un dispositivo SAR con `ramdisk_size=0` | usa magiskboot (§7) |
| Bootloop con kernel Team-420 4.4.241 | incompatibile con questa build di LOS 17.1 | non usarlo; OrangeFox ripristina il boot |
| `-Werror=missing-attributes` (crc32.c), `-Werror=unused-result` (lpm-levels.c) | `CONFIG_CC_WERROR=y` del defconfig Clang, compilato con GCC 11 | già risolto nel fragment (`# CONFIG_CC_WERROR is not set`) |
| `ATH9K_HTC` sparisce dalla `.config` | manca `CONFIG_WLAN_VENDOR_ATH=y` | già nel fragment; il controllo al passo 3 ferma la build |
| Panic a 0,35 s in `ipa_assert` (`dma_map_single failed`) | `swiotlb=1` nella cmdline di LOS 17.1 | `flash_nethunter.sh` lo rimuove |
| Panic `Unable to mount root fs` su crDroid | il bootloader aggiunge `skip_initramfs` | `CONFIG_INITRAMFS_IGNORE_SKIP_FLAG=y` |
| Fermo sul logo Redmi ~1 min, poi reset senza log | fstab nel device tree: first-stage init monta il `vendor` fisico (ora parte di `super`) | nodo fstab rimosso dal DTS |
| Nessun `wlan0` con il nostro kernel | `CONFIG_QCA_CLD_WLAN` spento nel defconfig | built-in nel fragment |
| Flash crDroid: `update_dynamic_partitions` fallisce | OrangeFox R11.1 non crea `/dev/block/by-name/super` | OrangeFox R12.0 `kernel_419` (o link manuale a `mmcblk0p63`) |
| Bootloop al primo avvio di crDroid | `/data` formattata prima del flash | Format Data **dopo** il flash della ROM |
| Recovery: `permission denied` su `/data` | recovery vecchia, non decifra la FBE di Android 14 | OrangeFox R12; Magisk via app + `fastboot flash boot` |
| `adb reboot recovery` riparte in Android | comportamento del bootloader | entra con Accensione + Volume Su |
| Immagine boot con due DTB | magiskboot separa `kernel` + `kernel_dtb` e li ricombina | `flash_nethunter.sh` cancella `kernel_dtb` |
| USB Arsenal: `No /dev/hidg0 or /dev/hidg1 is up` | crDroid crea una funzione configfs `hid.usb0` che occupa `hidg0`; i device escono come `hidg1`/`hidg2` | il `service.sh` del modulo `nethunter-kernel-modules` la rimuove al boot |
| ADB cade quando si cambia la funzione USB | `usbarsenal` resetta il gadget e riavvia `adbd` | ADB via WiFi persistente: `su -c setprop persist.adb.tcp.port 5555`, poi `adb connect <ip>:5555` |
| `hid-keyboard` scrive caratteri a caso | ogni riga di input è una **combinazione** di tasti premuti insieme | un tasto per riga (`h`, `e`, `space`…), o usa l'app *HID Attacks* |
| Il dongle OTG non viene rilevato (`typec_mode: Nothing attached`) dopo prove con USB Arsenal | porta rimasta in modalità dispositivo | riavvia il telefono con la periferica già collegata |
| `hcitool lescan`: `Set scan parameters failed: Input/output error` | dongle Bluetooth 2.x senza Low Energy | dongle BT 4.0+ (CSR8510 originale, RTL8761B) |
| `NFS_FS` sparisce dalla `.config` | il defconfig disattiva il menu `CONFIG_NETWORK_FILESYSTEMS` | già nel fragment (`CONFIG_NETWORK_FILESYSTEMS=y`) |
| `failed to connect to the docker API … docker.sock` | Docker Desktop spento | `open -a Docker` |
| Build "riuscita" senza `Image.gz-dtb` | vecchio script senza `pipefail` | risolto: ora la build fallisce davvero |
| Header netfilter in conflitto (`xt_DSCP.h` / `xt_dscp.h`, `ipt_TTL.h` / `ipt_ttl.h`) | filesystem macOS case-insensitive | dal 3 dicembre 2026 sorgente e oggetti stanno in volumi Docker case-sensitive: target netfilter di nuovo attivi, nessun workaround (§8.2) |
| `airmon-ng` non vede il WiFi interno | `CFG80211_WEXT` assente nel 4.4 | usa `iw` oppure il kernel 4.19 |
| Crash del WiFi interno sotto injection | bug remoteproc ATH10K | usa l'adattatore USB; per recuperare serve un riavvio |
| apt rotto nel chroot (`cron-daemon-common`) | pacchetto in stato `config-files` | `busybox_nh mount -o remount,suid /data`, poi `dpkg --purge --force-all cron-daemon-common` (vedi `scripts/fix_chroot_apt.sh`) |
| `insmod: invalid module format` | moduli compilati per un altro kernel | ricompila e ridistribuisci moduli e kernel insieme |
| Permessi negati su `.claude/` o su file del repo | file creati in passato con `sudo` (owner `root`) | `sudo chown -R $(whoami):staff <percorso>` |

---

## 13. Rischi e questioni aperte

- **Risolto (1° dicembre 2026): kernel 4.19 su Android 10.** Su LineageOS 17.1 il 4.19 arrivava fino a vold, ma la FBE `fileencryption=ice` creata dal 4.4 non si sbloccava (richiede `inlinecrypt`), e forzarla rischiava di rendere illeggibile `/data`. Si è passati a crDroid 14, la ROM 4.19 nativa. Dettagli in `.planning/phases/02-nethunter-core/02-02-SUMMARY.md`.
- **Modifiche al kernel necessarie per crDroid 14** (patch 0004 e fragment): `skip_initramfs` → `want_initramfs` (`CONFIG_INITRAMFS_IGNORE_SKIP_FLAG`), niente fstab nel device tree, `qcacld` built-in, binderfs disattivato. **Questo kernel non avvia più LOS 17.1** (manca la fstab DT).
- **BadBT (BT-03) in sospeso:** con un dongle BT 2.x l'accoppiamento usa il PIN legacy e il bersaglio non completa il pairing. Serve un dongle BT 4.0+ (SSP).
- **OTA di crDroid:** rimettono il kernel della ROM. Disattivali, o ripeti flash del kernel e modulo dopo l'aggiornamento.

### 13.1 Oltre questo punto

Quello che resta fuori non dipende dagli script ma dall'hardware chiuso. Andare oltre richiede reverse engineering:

| Limite | Perché | Cosa servirebbe |
|---|---|---|
| Bluetooth interno (WCN3990) non usabile da Kali | non è un'interfaccia HCI: passa dal trasporto proprietario Qualcomm verso il firmware, gestito da Android | driver di trasporto HCI per Linux, senza documentazione pubblica |
| WiFi interno senza iniezione | `qcacld` e il firmware WCN3990 sono chiusi e firmati; monitor mode al massimo parziale | patch del firmware (alla Nexmon), con firma da aggirare |
| Kernel fermo al 4.19 | ultimo ramo mantenuto per SDM660, driver vendor (display, camera, modem) solo per questo ramo | port su un kernel mainline (progetti come postmarketOS), perdendo parte dell'hardware |
| Prestazioni | 4 GB di RAM, Snapdragon 660 | niente: il cracking pesante va fatto altrove (hashcat su PC/GPU) |

Strade praticabili senza reverse engineering, con hardware esterno via OTG: adattatori Realtek (RTL8812AU per i 5 GHz,
RTL8188EUS), dongle BT 4.0+ con BLE, RTL-SDR, lettori NFC/RFID (PN532, Proxmark). Il kernel ha già quasi tutto: spesso basta un
modulo in più nel fragment e in `build_ath9k_module.sh` (§9.2). Lo stesso metodo vale per altri telefoni con bootloader
sbloccabile e sorgenti kernel pubblici: cambiano base, defconfig e patch (§15).

## 14. Pianificazione del lavoro (`.planning/`)

Il progetto è gestito con **GSD** (Get Shit Done) per Claude Code: ogni fase ha *CONTEXT* (decisioni), *RESEARCH*, *PLAN* eseguibili e *SUMMARY* dei risultati.

```mermaid
flowchart LR
    P1["Fase 1<br/>Kernel Foundation<br/>✅ ROM + NetHunter + test baseline"] --> P2["Fase 2<br/>NetHunter Core<br/>🔧 in corso"]
    P2 --> P3["Fase 3<br/>Driver WiFi esterni<br/>RTL8188EUS, OTG"]
    P3 --> P4["Fase 4<br/>System Integration<br/>packaging, RNDIS, netfilter MITM"]

    subgraph F2["Piani fase 2"]
        direction TB
        Q1["02-01 build kernel + moduli ✅"] --> Q2["02-02 flash_nethunter.sh"]
        Q1 --> Q3["02-03 modulo Magisk + firmware + SELinux"]
        Q2 & Q3 --> Q4["02-04 verify_wifi_bt.sh"]
    end
    P2 --- F2
```

| File | Ruolo |
|---|---|
| `PROJECT.md` | visione, vincoli, decisioni chiave |
| `REQUIREMENTS.md` | requisiti con ID (KERN, WIFI, HID, BT, NH, SYS) |
| `ROADMAP.md` | fasi, criteri di successo, mappatura dei requisiti |
| `STATE.md` | posizione corrente e continuità tra sessioni |
| `phases/NN-*/NN-CONTEXT.md` | decisioni vincolanti della fase (es. D-01…D-13) |
| `phases/NN-*/NN-MM-PLAN.md` / `-SUMMARY.md` | piano eseguibile / risultato |

Comandi tipici: `/gsd-resume-work`, `/gsd-progress`, `/gsd-execute-phase 02`, `/gsd-verify-work`. I tool GSD richiedono Node.js funzionante sull'host.

---

## 15. Fork e replica su un altro setup

**Stesso dispositivo, da zero:**

1. Clona questo repository e scarica ROM, OrangeFox, NetHunter, Magisk (§4.2). Il sorgente kernel lo scarica lo script.
2. Segui [`docs/REBUILD-FROM-ZERO.md`](docs/REBUILD-FROM-ZERO.md): build → recovery → ROM → Magisk → kernel → NetHunter → moduli → verifica.

**Adattarlo a un altro dispositivo:**

| Da cambiare | Dove |
|---|---|
| Sorgente kernel e defconfig | `KERNEL_BASE_URL` / `KERNEL_BASE_COMMIT` e `patches/kernel/` in `build_nethunter_4.19.sh`, `make … <device>_defconfig` in `docker_build.sh` |
| Target immagine (`Image.gz-dtb` vs `Image.gz` + `dtbo.img`) | passo 4/5 dello script |
| Partizione boot / slot A/B | comandi di flash (§7): su A/B usa `boot_a` / `boot_b` |
| SAR / ramdisk | se il `boot.img` ha un ramdisk, AnyKernel3 diventa un'opzione (github.com/osm0sis/AnyKernel3) |
| Toolchain | GCC (default) o Clang (§9.3), in base a quello per cui è pensato il kernel |

**Modificare il kernel:** lavora nel repo `Kernel/kernel-lavender-4.19` (o nel checkout del volume), fai commit, poi rigenera la serie: `git format-patch -o ../../patches/kernel 14aecc1db036` (cancella prima i vecchi `.patch`). La build successiva riapplica le patch da sola. Per un fork, aggiorna anche `PROJECT.md`, `ROADMAP.md` e la tabella di stato in questo README.

---

## 16. Decisioni chiave

| Decisione | Motivo |
|---|---|
| crDroid 14 (Android 14, 4.19) come base | LOS 17.1 (4.4, FBE `ice`) non è compatibile con un kernel 4.19 senza rischiare `/data`; crDroid 13 è ancora 4.4; crDroid 14 è la ROM 4.19 più recente disponibile |
| Kernel 4.19 SouthWest (pix106) | unico sorgente mantenuto con un `mac80211` utilizzabile; il 4.4 stock non ce l'ha |
| magiskboot invece di AnyKernel3 (D-01, D-03) | SAR, `ramdisk_size=0` |
| ath9k_htc come moduli + modulo Magisk (D-05…D-10) | firmware prima dell'insmod, aggiornabile senza riflashare |
| SELinux enforcing con `sepolicy.rule` (D-11, D-12) | niente `permissive` sulla cmdline del kernel |
| WiFi USB esterno come strumento principale | bug remoteproc di ATH10K |
| GCC 11 in Docker, `CC_WERROR` disattivato | build riproducibile su macOS; i warning GCC del defconfig Clang non sono errori reali |
| NetHunter completo (non Lite/Rootless) | serve il chroot Kali con tutti i tool |

---

## 17. Licenze e attribuzioni

| Cosa | Licenza | File |
|---|---|---|
| Script, Dockerfile, modulo Magisk, configurazione | **MIT** | [`LICENSE`](LICENSE) |
| Documentazione (`README.md`, `docs/`, `.planning/`) | **CC BY 4.0** | [`LICENSE-DOCS.md`](LICENSE-DOCS.md) |
| Patch del kernel (`patches/kernel/`) | **GPL-2.0-only** (come il kernel) | [`patches/kernel/README.md`](patches/kernel/README.md) |

Puoi usare, modificare e ridistribuire tutto, anche per progetti tuoi: basta citare l'origine.

- **Kernel Linux:** GPL-2.0. Sorgente: [pix106/android_kernel_xiaomi_southwest-4.19](https://github.com/pix106/android_kernel_xiaomi_southwest-4.19). Se distribuisci binari del kernel, devi rendere disponibili anche i sorgenti con le modifiche.
- **Kali NetHunter**, **kali-nethunter-kernel:** © Offensive Security / Kali Linux, con le rispettive licenze. Questo repository non li include.
- **AnyKernel3:** © osm0sis. **Magisk:** © topjohnwu (GPL-3.0). **OrangeFox:** © OrangeFox Recovery Project.
- ROM, recovery, NetHunter e Magisk non sono nel repository (cartelle `ROM/` e `Setup/` ignorate da git): si scaricano dalle fonti ufficiali (§4.2).
- Il firmware `htc_9271`/`htc_7010` del modulo Magisk viene scaricato da linux-firmware al momento della build (licenza nel file `LICENCE.open-ath9k-htc-firmware` di linux-firmware).
- Origine del progetto: [SysKrackLab](https://syskracklab.cc/guida-all-installazione-di-kali-nethunter-su-android/).

---

## 18. Ringraziamenti

> A **@drHacker** - per aver ispirato tutto questo anni fa piantando un piccolo seme.
>
> Grazie al **Syskrack Lab**, per aver reso questo, il prima, il dopo ed il durante realmente affascinante, stimolante ed appagante... senza, tutto questo non avrebbe alcun senso.
>
> Grazie a te che sei arrivato fin qui.
>
> Buona sperimentazione.
