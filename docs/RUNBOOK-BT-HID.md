# Runbook Bluetooth e HID — NetHunter su Redmi Note 7 (lavender)

Comandi e procedure per gli esercizi Bluetooth e HID del laboratorio, con il significato delle opzioni e dell'output. Il runbook WiFi è in [`RUNBOOK-WIFI.md`](RUNBOOK-WIFI.md).

> **Solo su dispositivi tuoi o con autorizzazione scritta.** Un'iniezione di tasti su un PC altrui è accesso abusivo (art. 615-ter c.p.); spoofing e connessioni Bluetooth non autorizzate rientrano nelle stesse norme. Usa un PC di prova e dispositivi Bluetooth tuoi.

Verifica rapida dello stato di tutto (dal Mac): `scripts/verify_wifi_bt.sh` (aggiungi `--bt-scan` per includere la scansione Bluetooth).

---

# Parte 1 — HID (il telefono diventa tastiera e mouse USB)

## 1.1 Come funziona
Il kernel ha il driver **USB gadget configfs** con la funzione `hid`. Quando lo attivi, il telefono collegato via cavo a un PC si presenta come una **tastiera** (`/dev/hidg0`) e un **mouse** (`/dev/hidg1`) USB, oltre ad ADB. Il PC non chiede conferme: le tastiere USB sono considerate fidate. È la stessa idea di un USB Rubber Ducky.

## 1.2 Preparazione (una volta per sessione)
1. **ADB via WiFi**: il cambio di funzione USB riavvia `adbd`, quindi via cavo perderesti la connessione.
   ```bash
   adb shell su -c "setprop persist.adb.tcp.port 5555"      # già impostato sul telefono
   adb connect <IP-telefono>:5555                           # IP: Impostazioni → Info → Stato, o `ip -br addr show wlan0`
   ```
2. Collega il telefono al **PC bersaglio di prova** con il cavo USB.
3. **NetHunter → USB Arsenal**:
   - *Target*: il sistema del bersaglio (`Windows`, `Mac OS`, `Linux`): cambia le funzioni ammesse (per esempio RNDIS non va su Mac);
   - *USB function*: **`hid,adb`** (o `adb,hid`);
   - *idVendor / idProduct / manufacturer / product / serial*: puoi lasciarli vuoti (default) o imitare una tastiera reale (per esempio Logitech `0x046d`). Servono a far "sembrare" il dispositivo qualcos'altro;
   - **Set USB function**.
4. Verifica: `adb shell ls -l /dev/hidg0 /dev/hidg1`.

Sul Mac compare l'"Assistente configurazione tastiera": si può chiudere.

## 1.3 Primo test (testo innocuo)
Apri un editor di testo sul PC bersaglio e mettilo **in primo piano**: i tasti finiscono nella finestra attiva, qualunque essa sia.

Da NetHunter: **HID Attacks** → scheda testo → scrivi la frase → seleziona il layout di tastiera del bersaglio → **Execute**.

Da riga di comando (dal Mac):
```bash
adb shell 'su -c "sleep 10; for k in h e l l o space w o r l d; do echo \$k | /data/data/com.offsec.nethunter/scripts/bin/hid-keyboard /dev/hidg0 keyboard; done"'
```
`hid-keyboard /dev/hidg0 keyboard` legge da stdin **una combinazione per riga**:
| Riga | Effetto |
|---|---|
| `a` | tasto A |
| `space`, `enter`, `tab`, `esc`, `backspace` | tasti speciali |
| `--left-shift a` | Shift+A (A maiuscola) |
| `--left-meta space` | Cmd+Spazio (Mac) / Win+Spazio |
| `--left-ctrl --left-alt t` | Ctrl+Alt+T (terminale su molte distro Linux) |
| `a b c` sulla **stessa** riga | A, B, C premuti **insieme** (non "abc") |

## 1.4 DuckyScript
NetHunter → **DuckyHunter**: scrivi o carica uno script DuckyScript, lo converte in tasti e lo esegue.
```
REM esercizio: apre un editor e scrive un messaggio (Mac)
DELAY 1000
GUI SPACE
DELAY 500
STRING TextEdit
ENTER
DELAY 1500
STRING Test HID dal laboratorio NetHunter
```
| Comando | Significato |
|---|---|
| `REM` | commento |
| `DELAY n` | pausa di n millisecondi (lascia tempo al PC di aprire le finestre) |
| `STRING testo` | digita il testo |
| `ENTER`, `TAB`, `ESC` | tasti |
| `GUI x` / `WINDOWS x` / `COMMAND x` | tasto Win/Cmd + x |
| `CTRL x`, `ALT x`, `SHIFT x` | modificatori |

## 1.5 Layout di tastiera
L'HID invia **codici di tasto**, non caratteri: il PC li interpreta con il **suo** layout. Lettere e numeri escono uguali; simboli come `/ - @ " ; :` cambiano tra layout US e italiano. In HID Attacks / DuckyHunter imposta il layout del bersaglio (per esempio *it*). Da riga di comando i nomi dei tasti sono quelli US.

## 1.6 Ripristino
NetHunter → USB Arsenal → funzione **`adb`** (o *reset*). Se una periferica OTG non viene più vista dopo le prove: **riavvia il telefono** con la periferica collegata.

---

# Parte 2 — Bluetooth

## 2.1 Hardware: perché serve un dongle
Il Bluetooth interno (Qualcomm WCN3990) è gestito dallo stack di Android e **non è visibile a Kali** come interfaccia HCI. Gli strumenti Linux (`hciconfig`, `hcitool`, `bluetoothctl`, Bluetooth Arsenal) usano un **dongle USB via OTG**, con driver `btusb` caricato dal modulo Magisk `nethunter-kernel-modules`.

| Dongle | Bluetooth | Uso |
|---|---|---|
| Conwise CW6622 (`0e5e:6622`, quello di prova) | 2.x classico | scansione classica, RFCOMM, HID classico. **Niente BLE**. Indirizzo fisso `11:11:11:11:11:11` (clone) |
| CSR8510 originale | 4.0 | classico + BLE |
| Realtek RTL8761B/BU | 5.0 | classico + BLE, serve il firmware `rtl_bt/rtl8761b*` nel modulo Magisk |

Collega il dongle con l'adattatore OTG. Se non compare: riavvia il telefono con il dongle collegato.

## 2.2 Comandi di base (chroot Kali, come root)
```bash
hciconfig                    # elenco adattatori: hci0, bus USB, indirizzo (BD Address), UP/DOWN
hciconfig hci0 up            # accende l'adattatore
hciconfig -a hci0            # dettagli: features, packet type, classe, nome
hcitool dev                  # adattatori disponibili
```
Campi di `hciconfig -a`:
| Campo | Significato |
|---|---|
| `BD Address` | indirizzo Bluetooth (l'equivalente del MAC) |
| `UP RUNNING` | acceso e operativo |
| `Features` | capacità del chip. Se manca il supporto LE, `lescan` fallisce |
| `Class` | tipo di dispositivo annunciato (per esempio `0x000104` = computer desktop). Si può cambiare per fingersi una tastiera |
| `Name` | nome annunciato |

## 2.3 Ricognizione
```bash
hcitool scan                 # Bluetooth classico: dispositivi in modalità "visibile" (inquiry, ~10 s)
hcitool inq                  # come scan ma con la classe del dispositivo, senza nome
hcitool lescan               # BLE (solo dongle 4.0+)
bluetoothctl                 # shell interattiva:
#   power on / scan on / devices / info <MAC> / scan off
```
- I dispositivi moderni sono "visibili" solo con la schermata Bluetooth aperta: per l'esercizio, apri le impostazioni Bluetooth del tuo telefono o PC di prova.
- `sdptool browse <MAC>` elenca i **servizi** offerti (profili HID, audio, porta seriale/RFCOMM…), cioè la superficie d'attacco.
- `l2ping <MAC>` verifica se il dispositivo risponde anche quando non è visibile (se conosci l'indirizzo).

## 2.4 Bluetooth Arsenal (app NetHunter)
NetHunter → **Bluetooth Arsenal**: interfaccia grafica per scansione, `sdptool`, `spooftooph` (cambio nome/classe/indirizzo), **Carwhisperer** e **BadBT**. Seleziona `hci0` come interfaccia.

## 2.5 BadBT (tastiera Bluetooth emulata)
Concetto: il telefono si annuncia come **tastiera Bluetooth** (classe 0x002540, profilo HID via `CONFIG_BT_HIDP`); il bersaglio, una volta accoppiato, accetta i tasti come da una tastiera vera. Usa gli stessi script DuckyScript dell'HID USB.
1. Bluetooth Arsenal → BadBT → interfaccia `hci0`, nome della "tastiera".
2. Sul **tuo** dispositivo di prova: cerca dispositivi Bluetooth e accoppia la tastiera.
3. Esegui il payload DuckyScript.
Rispetto all'HID USB: niente cavo, ma serve l'accoppiamento sul bersaglio. Per questo l'attacco realistico si basa su dispositivi già accoppiati o su utenti che accettano la richiesta.

## 2.6 Problemi frequenti
| Sintomo | Causa | Rimedio |
|---|---|---|
| Nessun `hci0` | dongle non rilevato o `btusb` non caricato | riavvia con il dongle collegato; log `/data/local/tmp/nethunter-kernel-modules.log` |
| `Set scan parameters failed: Input/output error` su `lescan` | dongle senza BLE | dongle 4.0+ |
| `hcitool scan` non trova niente | nessun dispositivo in modalità visibile | apri le impostazioni Bluetooth sul dispositivo di prova |
| `Can't init device hci0: Operation not possible due to RF-kill` | blocco radio | `rfkill unblock bluetooth` |
| BadBT: il bersaglio vede la tastiera ma chiede un codice che non si può confermare | dongle BT 2.x: accoppiamento *legacy PIN*, niente SSP | dongle BT 4.0+ (SSP "Just Works"); in alternativa avvia l'accoppiamento dal telefono con `bluetoothctl pair <MAC>` e agente con PIN fisso `0000` |
| Due dongle CW6622 si confondono | indirizzo fisso `11:11:…` | `spooftooph -i hci0 -a <nuovo MAC>` (se il chip lo supporta) |

---

## Nota su SELinux
All'avvio del chroot l'app NetHunter imposta SELinux in **Permissive** (`setenforce 0`; impostazioni dell'app → SELinux). È il comportamento standard di NetHunter. Decisione 2026-12-01: Permissive **accettato** (dispositivo da laboratorio orientato all'attacco); `scripts/verify_wifi_bt.sh` lo segnala come PASS.
