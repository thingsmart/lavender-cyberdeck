# Runbook WiFi — NetHunter su Redmi Note 7 (lavender)

Procedure e comandi per gli esercizi WiFi del laboratorio, con il significato di ogni opzione e di ogni colonna dell'output.

> **Solo su reti tue o con autorizzazione scritta.** Monitor mode passivo è ascolto; deauth, injection, rogue AP e cracking su reti di terzi sono reati (in Italia, tra gli altri, artt. 615-ter, 617-quater e 617-quinquies c.p.). Usa un access point di laboratorio dedicato: un vecchio router con SSID tipo `LAB-NH` e una password che conosci.

---

## 0. Setup e interfacce

| Interfaccia | Cos'è | Usarla per gli attacchi? |
|---|---|---|
| `wlan0` | WiFi interno (Qualcomm WCN3990, driver qcacld) usato da Android | **No**: crasha sotto injection (bug remoteproc) |
| `wlan1`, `p2p0` | interfacce aggiuntive del driver interno | No |
| `wlan2` | **TP-Link TL-WN722N v1** (Atheros AR9271, driver `ath9k_htc`) via OTG | **Sì** |
| `wlan2mon` | `wlan2` in monitor mode, creata da `airmon-ng` | Sì |

Apri **NetHunter Terminal → Kali** (oppure da Mac: `adb shell`, poi `su`, poi `bootkali`). Tutti i comandi sotto vanno dati come root nel chroot Kali.

```bash
ip -br link                    # elenco interfacce: deve esserci wlan2
iw dev                         # interfacce wireless, tipo (managed/monitor), canale
iw dev wlan2 info              # MAC, tipo, canale dell'adattatore
dmesg | grep -iE 'ath9k|htc|9271' | tail     # driver e firmware caricati?
cat /data/local/tmp/nethunter-kernel-modules.log   # (da Android) log insmod al boot
```

Se `wlan2` non compare: scollega e ricollega l'adattatore, controlla `dmesg`; se il log dice `kernel mismatch`, rigenera il modulo con `./build_ath9k_module.sh` dopo aver ricompilato il kernel.

---

## 1. Monitor mode

```bash
airmon-ng                     # elenca le interfacce e il driver di ciascuna
airmon-ng check               # mostra processi che possono interferire (wpa_supplicant, NetworkManager...)
airmon-ng start wlan2         # crea wlan2mon in monitor mode
iw dev wlan2mon info          # deve dire "type monitor"
iwconfig wlan2mon             # idem (Mode:Monitor) — serve `apt install wireless-tools`, non incluso nel rootfs
airmon-ng stop wlan2mon       # torna a managed quando hai finito
```

- `airmon-ng check kill` **ferma** i processi che interferiscono. Su Android può interrompere il WiFi di sistema (e ADB via WiFi): lavora con ADB via USB, o salta il `kill` se tutto funziona.
- Alternativa senza airmon-ng:
  ```bash
  ip link set wlan2 down && iw dev wlan2 set type monitor && ip link set wlan2 up
  iw dev wlan2 set channel 6
  ```

### Test di injection
```bash
aireplay-ng -9 wlan2mon                 # test generico: deve dire "Injection is working!"
aireplay-ng -9 -a <BSSID> wlan2mon      # test verso un AP specifico (il tuo)
```
La percentuale indica quante risposte l'AP ha dato ai pacchetti iniettati: 30-100% va bene.

---

## 2. Ricognizione: trovare reti, BSSID, canali e client

```bash
airodump-ng wlan2mon                    # scansione di tutti i canali 2,4 GHz (salta da un canale all'altro)
airodump-ng --band g wlan2mon           # solo 2,4 GHz (l'AR9271 non fa i 5 GHz)
airodump-ng -c 6 wlan2mon               # resta fisso sul canale 6
```

### Glossario
| Termine | Significato |
|---|---|
| **SSID / ESSID** | il nome della rete (`LAB-NH`). Può essere nascosto: compare come `<length: N>` |
| **BSSID** | l'indirizzo MAC della radio dell'access point. Identifica *quel* AP; due AP con lo stesso SSID hanno BSSID diversi |
| **STATION** | il MAC di un client (telefono, PC) |
| **Canale** | frequenza su cui l'AP trasmette: 1-13 in 2,4 GHz (1, 6, 11 non si sovrappongono) |

### Parte alta dell'output (gli access point)
| Colonna | Significato | Cosa ci fai |
|---|---|---|
| `BSSID` | MAC dell'AP | è il valore per `--bssid` / `-a` |
| `PWR` | potenza del segnale in dBm (più vicino a 0 = più forte; -40 ottimo, -80 debole) | -1 = il driver non lo riporta o sei troppo lontano |
| `Beacons` | annunci ricevuti dall'AP | se cresce, lo stai sentendo |
| `#Data` | pacchetti dati catturati | se cresce, c'è traffico (client attivi) |
| `#/s` | pacchetti dati al secondo negli ultimi 10 s | |
| `CH` | canale | è il valore per `-c` |
| `MB` | velocità massima supportata (54 = 802.11g, `e` = QoS, `11e`) | |
| `ENC` | cifratura: `OPN`, `WEP`, `WPA`, `WPA2`, `WPA3` | WPA3 resiste a handshake/PMKID |
| `CIPHER` | `CCMP` (AES), `TKIP`, `GCMP` | |
| `AUTH` | `PSK` (password condivisa), `MGT` (enterprise/802.1X), `SAE` (WPA3) | gli attacchi a dizionario valgono per `PSK` |
| `ESSID` | nome della rete | |

### Parte bassa (i client)
| Colonna | Significato |
|---|---|
| `BSSID` | AP a cui il client è collegato (`(not associated)` = client che cerca reti) |
| `STATION` | MAC del client: è il valore per `-c` di `aireplay-ng --deauth` |
| `PWR` | segnale del client |
| `Rate` | velocità AP→client / client→AP |
| `Lost` | pacchetti persi (alto = segnale scarso o interferenze) |
| `Frames` | pacchetti visti dal client |
| `Notes` | eventi, per esempio `EAPOL` quando passa l'handshake |
| `Probes` | SSID che il client sta cercando (reti salvate nel dispositivo) |

Tasti utili in `airodump-ng`: `a` cambia sezione mostrata, `s` cambia ordinamento, `Space` pausa, `q` esci.

### Come trovo i dati della MIA rete e del MIO client
- **SSID**: è il nome che vedi nelle impostazioni WiFi.
- **BSSID e canale del tuo AP**:
  - nell'interfaccia web del router (Stato → Wireless), oppure
  - da un telefono o PC collegato: su macOS tieni premuto **Option** e clicca l'icona WiFi (mostra BSSID e canale); su Android, *Impostazioni → WiFi → rete → Avanzate*; su Linux `iw dev wlan0 link`;
  - in `airodump-ng`: la riga con il tuo ESSID.
- **MAC del tuo client** (la STATION da usare nella deauth):
  - Android: *Impostazioni → WiFi → (rete) → Privacy / Indirizzo MAC*. **Attenzione**: Android, iOS e Windows usano per default un **MAC casuale per ogni rete**; quello che conta è quello mostrato *per quella rete*, non il MAC hardware;
  - macOS: *Impostazioni → WiFi → Dettagli → Indirizzo WiFi* (anche qui può essere privato o rotante);
  - nel router: elenco dispositivi connessi / tabella DHCP;
  - in `airodump-ng`: collega il client mentre guardi la parte bassa. Compare una STATION nuova con BSSID = il tuo AP.
- **Produttore da un MAC**: i primi 3 byte (OUI) identificano il produttore. `airodump-ng --manufacturer wlan2mon` lo mostra; i MAC casuali hanno il secondo carattere 2, 6, A o E (bit "locally administered") e non hanno un produttore.

---

## 3. Cattura dell'handshake WPA2 (sul tuo AP)

```bash
airodump-ng -c 6 --bssid AA:BB:CC:DD:EE:FF -w lab wlan2mon
```
| Opzione | Significato |
|---|---|
| `-c 6` | resta **fisso sul canale 6** (quello dell'AP). Senza `-c` airodump salta tra i canali e perde pacchetti |
| `--bssid AA:BB:…` | mostra e salva solo il traffico di quell'AP |
| `-w lab` | prefisso dei file: crea `lab-01.cap` (pacchetti), `lab-01.csv`, ecc. (`-02`, `-03` alle catture successive) |

In un **secondo terminale**, forza la riconnessione del tuo client:
```bash
aireplay-ng --deauth 5 -a AA:BB:CC:DD:EE:FF -c 11:22:33:44:55:66 wlan2mon
```
| Opzione | Significato |
|---|---|
| `--deauth 5` (o `-0 5`) | invia **5 raffiche** di pacchetti di deautenticazione (ogni raffica = 64 pacchetti, 128 se c'è `-c`). `0` = all'infinito: non usarlo |
| `-a <BSSID>` | AP per conto del quale si inviano i pacchetti (si finge l'AP) |
| `-c <STATION>` | client da disconnettere. **Senza `-c` colpisci tutti i client dell'AP**: in laboratorio specifica sempre il tuo |

Quando il client si riconnette, in alto a destra in airodump compare **`WPA handshake: AA:BB:…`** (e `EAPOL` nella colonna Notes). A quel punto ferma tutto con `Ctrl+C`.

Verifica che l'handshake sia completo:
```bash
aircrack-ng lab-01.cap        # deve elencare l'AP con "(1 handshake)"
```

Spesso la deauth non serve: basta spegnere e riaccendere il WiFi del client mentre catturi.

---

## 4. PMKID (senza client)

Alcuni AP danno, alla prima richiesta di associazione, un PMKID derivato dalla password.
```bash
hcxdumptool -i wlan2 -w lab.pcapng --rds=1      # usa l'interfaccia in managed, gestisce lui il monitor
#   (fermalo dopo 1-2 minuti con Ctrl+C)
hcxpcapngtool -o lab.hc22000 lab.pcapng         # estrae PMKID e handshake in formato hashcat
```
Le opzioni di `hcxdumptool` cambiano tra le versioni: controlla `hcxdumptool -h`. Per limitarti al tuo AP usa il filtro BPF descritto nell'help (`--bpf`).

---

## 5. Cracking offline

La password non viaggia mai in chiaro: si provano parole candidate finché una genera lo stesso valore dell'handshake. Funziona **solo se la password è nella lista** (o è generabile dalle regole): una password lunga e casuale non si recupera.

```bash
gunzip /usr/share/wordlists/rockyou.txt.gz      # una volta sola
aircrack-ng -w /usr/share/wordlists/rockyou.txt -b AA:BB:CC:DD:EE:FF lab-01.cap
```
| Opzione | Significato |
|---|---|
| `-w` | wordlist |
| `-b` | BSSID da attaccare (se il .cap contiene più reti) |

Il telefono è lento. Sul Mac, con la GPU, `hashcat` è molto più veloce:
```bash
adb pull /data/local/nhsystem/kali-arm64/root/lab.hc22000 .
hashcat -m 22000 lab.hc22000 rockyou.txt          # 22000 = WPA-PBKDF2-PMKID+EAPOL
# per un .cap: convertilo prima con hcxpcapngtool
```

Esercizio didattico utile: imposta sul router di laboratorio una password presente in rockyou, poi una lunga e casuale, e confronta.

---

## 6. WPS

```bash
wash -i wlan2mon                     # AP con WPS attivo: colonne Lck (bloccato) e Vendor
reaver -i wlan2mon -b <BSSID> -c 6 -K 1 -vv     # -K 1 = attacco Pixie Dust
```
Molti router recenti bloccano il WPS dopo pochi tentativi (`Lck: Yes`). Se il router di laboratorio ha WPS, è un buon esempio del perché va disattivato.

---

## 7. Rogue AP / Evil Twin / MANA

Si crea un AP finto (stesso SSID del tuo AP di laboratorio, o che risponde ai `Probes` dei client) per mostrare come i dispositivi si collegano automaticamente a reti note.
- App NetHunter → **MANA Wireless Toolkit** (configura hostapd-mana, DHCP, DNS).
- Serve un'interfaccia che fa l'AP (`wlan2`, in modalità AP, non monitor) e una per l'uscita a Internet, se vuoi far navigare i client (il WiFi interno o i dati mobili).

---

## 8. Dopo l'esercizio

```bash
airmon-ng stop wlan2mon
# se avevi usato "airmon-ng check kill":
#   riattiva il WiFi dalle impostazioni Android o riavvia il telefono
```
Cancella le catture che contengono traffico di altri dispositivi.

---

## 9. Problemi frequenti

| Sintomo | Causa | Rimedio |
|---|---|---|
| `wlan2` non compare | adattatore non riconosciuto o moduli non caricati | `dmesg`, log in `/data/local/tmp/nethunter-kernel-modules.log`, ricollega l'adattatore |
| `fixed channel wlan2mon: -1` | un processo cambia canale | `airmon-ng check kill` oppure `iw dev wlan2mon set channel 6` |
| Nessun handshake | client lontano o deauth ignorata (802.11w/PMF attivo) | avvicinati, riconnetti il client a mano; con PMF obbligatorio la deauth non funziona |
| `PWR -1` | client/AP fuori portata o driver che non riporta il valore | avvicinati |
| Il WiFi di Android sparisce | `airmon-ng check kill` | riattivalo dalle impostazioni |
| Reti a 5 GHz non visibili | l'AR9271 è solo 2,4 GHz | serve un adattatore dual-band (RTL8812AU, fase futura) |
