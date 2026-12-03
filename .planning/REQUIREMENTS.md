# Requirements: Kali NetHunter for Lavender (crDroid 14 / Android 14)

**Defined:** 2026-02-08
**Core Value:** Every NetHunter attack vector must work out of the box after flashing — WiFi monitor mode, HID attacks, Bluetooth attacks, and external USB adapter support.

## v1 Requirements

Requirements for initial release. Each maps to roadmap phases.

### Kernel Foundation

- [x] **KERN-01**: Locate and validate a 4.19 kernel source for lavender (SDM660) — pix106 SouthWest 4.19.325
- [x] **KERN-02**: Reproducible Docker build pipeline (`build_nethunter_4.19.sh`, GCC 11 + ccache; Clang 14 available)
- [x] **KERN-03**: Custom kernel boots the base ROM (crDroid 14) with root and SELinux

### WiFi Attacks

- [x] **WIFI-01**: User can put external USB WiFi adapter into monitor mode
- [x] **WIFI-02**: User can inject packets via external USB WiFi adapter (verified with aireplay-ng -9 on wlan2mon, 2026-12-01: 30/30 = 100%)
- [x] **WIFI-03**: ath9k_htc driver loaded and functional for TL-WN722N v1 (AR9271 chipset)
- [ ] **WIFI-04**: RTL8188EUS driver loaded and functional for TL-WN722N v2/v3

### HID Attacks

- [x] **HID-01**: USB HID gadget functional — device emulates keyboard when connected to target via USB
- [ ] **HID-02**: DuckyScript payloads execute successfully via NetHunter HID interface

### Bluetooth Attacks

- [x] **BT-01**: CONFIG_BT_BNEP, CONFIG_BT_HIDP, CONFIG_BT_RFCOMM all enabled in kernel config
- [x] **BT-02**: User can scan for Bluetooth devices using hcitool from chroot (USB dongle; internal BT not exposed as HCI)
- [ ] **BT-03**: BadBT keyboard emulation works against target device — *on hold 2026-12-03*: target sees `NH-Lab-Keyboard` but legacy PIN pairing fails with the BT 2.x CW6622 clone dongle; retry with a BT 4.0+ dongle (SSP)

### NetHunter Ecosystem

- [x] **NH-01**: Kalifs chroot mounts at /data/local/nhsystem/kali-arm64 (kalifs symlink) and Kali tools execute correctly
- [ ] **NH-02**: Packaging: kernel via `flash_nethunter.sh` (magiskboot) + modules/firmware via Magisk module ✓; a single flashable ZIP for OrangeFox is still to do

### System Integration

- [x] **SYS-01**: ~~SELinux enforcing~~ — **descoped 2026-12-01**: Permissive accepted (set by the NetHunter app when the chroot starts); kernel and ROM still boot Enforcing
- [x] **SYS-02**: Internal WiFi functional for basic connectivity after custom kernel flash
- [x] **SYS-03**: USB OTG functional for external WiFi adapters and peripherals
- [ ] **SYS-04**: USB Ethernet gadget (RNDIS/NCM) functional — device usable as network gateway
- [ ] **SYS-05**: Advanced netfilter/iptables rules functional for MITM operations (mitmproxy, bettercap)

## v2 Requirements

Deferred to future release. Tracked but not in current roadmap.

### NetHunter Ecosystem

- **NH-03**: NetHunter Android app installed and fully integrated with all attack interfaces
- **NH-04**: Full NetHunter installer ZIP (kernel + app + kalifs in one flashable package)

### WiFi

- **WIFI-05**: RTL8812AU driver for 5GHz pentesting adapters (Alfa AWUS036ACH)

### Kernel

- **KERN-04**: Vendor module ABI match — camera and GPU modules functional after kernel flash

### Network

- **NET-01**: NFS filesystem support for sharing kalifs across devices

## Out of Scope

Explicitly excluded. Documented to prevent scope creep.

| Feature | Reason |
|---------|--------|
| Camera optimization | Dedicated lab device — camera not needed |
| VoLTE/carrier features | Not a daily-driver phone |
| Android 10 / LOS 17.1 support | Abandoned 2026-12-01: FBE ice incompatible with 4.19 |
| GKI 2.0 kernel (5.4+) | SDM660 doesn't support GKI, requires legacy kernel |
| Internal WiFi monitor mode | ATH10K has known remoteproc crash — external USB adapters are primary |
| OTA updates | Custom kernel blocks OTA, manual flashing expected |
| dm-verity / secure boot | Incompatible with custom kernels by design |

## Traceability

Which phases cover which requirements. Updated during roadmap creation.

| Requirement | Phase | Status |
|-------------|-------|--------|
| KERN-01 | Phase 1 | Pending |
| KERN-02 | Phase 1 | Pending |
| KERN-03 | Phase 1 | Pending |
| WIFI-01 | Phase 2 | Pending |
| WIFI-02 | Phase 2 | Pending |
| WIFI-03 | Phase 3 | Pending |
| WIFI-04 | Phase 3 | Pending |
| HID-01 | Phase 2 | Pending |
| HID-02 | Phase 2 | Pending |
| BT-01 | Phase 2 | Pending |
| BT-02 | Phase 2 | Pending |
| BT-03 | Phase 2 | On hold (needs BT 4.0+ dongle) |
| NH-01 | Phase 4 | Pending |
| NH-02 | Phase 4 | Pending |
| SYS-01 | Phase 2 | Pending |
| SYS-02 | Phase 4 | Pending |
| SYS-03 | Phase 3 | Pending |
| SYS-04 | Phase 4 | Pending |
| SYS-05 | Phase 4 | Pending |

**Coverage:**
- v1 requirements: 19 total
- Mapped to phases: 19
- Unmapped: 0

---
*Requirements defined: 2026-02-08*
*Last updated: 2026-02-08 after roadmap creation*
