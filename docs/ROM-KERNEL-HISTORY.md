# Storico di ROM e kernel valutati — Redmi Note 7 (lavender)

ROM e kernel provati o analizzati tra il 2023 e il dicembre 2026, con il motivo della scelta o dello scarto.
I file non sono nel repository: questo documento è lo storico. Dettagli tecnici nei riepiloghi di `.planning/phases/`.

## Scelta attuale

| Componente | Versione | Perché |
|---|---|---|
| ROM | **crDroid 14 v10.11** (`crDroidAndroid-14.0-20241213-lavender-v10.11.zip`, Android 14) | ROM con kernel 4.19 nativo: il nostro 4.19 si avvia con tre correzioni (patch 0004) |
| Kernel | **pix106 SouthWest 4.19.325** (`android_kernel_xiaomi_southwest-4.19` @ `14aecc1db036`) + `patches/kernel/` | unico 4.19 mantenuto per SDM660; ha `mac80211`, moduli, configfs HID |
| Recovery | **OrangeFox R12.0 kernel_419** | le R11.1 non vedono la partizione `super` delle ROM con partizioni dinamiche |
| Root | Magisk 31.1 (installato dall'app) | OrangeFox non decifra /data di Android 14 |
| NetHunter | 2026.3 generic arm64 full | |

## ROM

| ROM | Android | Kernel | Esito | Motivo |
|---|---|---|---|---|
| MIUI 12.5.3 Global (`V12.5.3.0.QFGMIXM`) | 10 | 4.4 | solo firmware | ROM di fabbrica; il suo pacchetto firmware resta il riferimento per modem/DSP |
| LineageOS 17.1 "kek" unofficial (2020-10-25) | 10 | 4.4.302 | **usata fino al 30/11/2026**, poi abbandonata | nel 4.4 manca `mac80211` (niente WiFi USB) e mancano i moduli. Il 4.19 si avvia fino a vold, ma la cifratura FBE `fileencryption=ice` creata dal 4.4 non si sblocca: forzarla rischiava /data |
| LineageOS 20 | 13 | — | non disponibile | mai uscita stabile per lavender (thread XDA chiuso, supporto ufficiale terminato) |
| LineageOS 21 unofficial (2024-09-16) | 14 | 4.19 | scaricata, non adottata | build non ufficiale; crDroid 14 è più aggiornata ed è basata sulla stessa LineageOS 21 |
| crDroid 13 v9.12 (2023-12-15) | 13 | 4.4 "Mimir" | scartata | ancora kernel 4.4: stessi limiti di LOS 17.1 |
| **crDroid 14 v10.11 (2024-12-13)** | 14 | 4.19 | **in uso dal 1/12/2026** | ROM 4.19 nativa, partizioni dinamiche retrofit (`super` = system+vendor+cust) |
| Port OxygenOS (`LavenderOOS`, base OnePlus 7) | 10 | — | scartata | port non ufficiale, solo riferimento; non adatta a un dispositivo di laboratorio |

## Kernel

| Kernel | Versione | Esito | Motivo |
|---|---|---|---|
| Kernel della LOS 17.1 (OrangeFox-LOS20+) | 4.4.302 | scartato | `CONFIG_MAC80211`, `CONFIG_MODULES`, `CONFIG_CFG80211_WEXT` assenti |
| Team-420 NetHunter v3.5 (sorgente) | 4.4.234 | abbandonato | build riuscita, ma la variante 4.4.241 va in bootloop su LOS 17.1 e non ha `ath9k_htc` (TL-WN722N v1) |
| NetHunter precompilato `2020-11-13 lavender oldcam ten` | 4.4 | solo riferimento | bootloop su LOS 17.1 |
| LineageOS `android_kernel_xiaomi_sdm660` | 4.4 / 4.19 | non usato | supporto ufficiale terminato, rami non mantenuti |
| **pix106 SouthWest** | **4.19.325** | **in uso** | build in Docker (GCC 11) + 5 patch: ADSP PIL, NFS, filtro printk, boot su crDroid 14, sdhci |

## Cronologia

```mermaid
timeline
    title lavender: percorso del progetto
    2023-2024 : LOS 17.1 + kernel 4.4 : NetHunter 2024.1 nel chroot, niente WiFi USB
    2025 : Team-420 4.4 e kernel precompilati : bootloop, niente ath9k_htc
    feb-apr 2026 : pix106 4.19.325 compilato : prove su LOS 17.1 (fase 01)
    30 nov 2026 : 4.19 su LOS 17.1 : si ferma su vold (FBE ice) → serve una ROM 4.19
    1 dic 2026 : crDroid 14 + 4.19 : boot, WiFi interno, NetHunter 2026.3, ath9k_htc, HID, BT
    3 dic 2026 : build riproducibile : base fissa + patch, volumi Docker case-sensitive
```

Log dei boot falliti con il 4.19: [`boot-logs/`](boot-logs/README.md).
