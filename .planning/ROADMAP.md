# Roadmap: Kali NetHunter for Lavender (crDroid 14 / Android 14)

## Overview

**REVISED 2026-12-01:** base ROM is now crDroid 14 (Android 14, 4.19). Phase 2 complete: custom 4.19.325 kernel flashed, NetHunter 2026.3, WiFi USB / HID / Bluetooth (USB dongle) verified. See `phases/02-nethunter-core/02-0[1-4]-SUMMARY.md`.

**REVISED 2026-04-17:**
- Target Android 10 (LineageOS 17.1) instead of LOS 20/13 - LOS 20 never existed for lavender
- LineageOS 17.1 installed as base ROM
- NetHunter 2024.1 generic installed and working
- Testing attack vectors: WiFi monitor mode, HID, Bluetooth

Port Kali NetHunter to Redmi Note 7 (lavender). Build Android 10-compatible kernel from LOS 17.1 source, apply NetHunter patches with Bluetooth attack support enabled, integrate external USB WiFi drivers for monitor mode and packet injection, and package as a flashable ZIP with full NetHunter ecosystem integration. Every attack vector must work out of the box in SELinux enforcing mode.

## Phases

**Phase Numbering:**
- Integer phases (1, 2, 3): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [x] **Phase 1: Kernel Foundation** - Locate LOS 20 kernel source and establish Clang 14+ build pipeline
- [x] **Phase 2: NetHunter Core** - Apply NetHunter patches for WiFi monitor mode, HID attacks, and Bluetooth attacks
- [ ] **Phase 3: External WiFi Drivers** - Build and integrate USB WiFi adapter drivers for attack tools
- [ ] **Phase 4: System Integration** - Package with AnyKernel3 and full NetHunter ecosystem

## Phase Details

### Phase 1: Kernel Foundation
**Goal**: Stock LineageOS 20 kernel builds and boots successfully on device
**Depends on**: Nothing (first phase)
**Requirements**: KERN-01, KERN-02, KERN-03
**Success Criteria** (what must be TRUE):
  1. LineageOS 20 kernel source for lavender (SDM660) is located and validated
  2. Docker build environment with Clang 14+ toolchain compiles kernel successfully
  3. Stock LOS 20 kernel boots on device and passes basic validation (wifi connects, Magisk root preserved)
  4. Extracted kernel version string matches vendor modules for ABI compatibility
**Plans**: 3 plans

Plans:
- [x] 01-01-PLAN.md — Clone 4.19 kernel source + Docker Clang 14 build environment (✅ 2026-02-08, 9min)
- [ ] 01-02-PLAN.md — Compile stock kernel with Clang + AnyKernel3 flashable ZIP packaging
- [ ] 01-03-PLAN.md — Flash on device and verify boot, WiFi, Magisk root (checkpoint)

### Phase 2: NetHunter Core
**Goal**: NetHunter-patched kernel enables WiFi monitor mode, HID attacks, and Bluetooth attacks
**Depends on**: Phase 1
**Requirements**: WIFI-01, WIFI-02, HID-01, HID-02, BT-01, BT-02, BT-03, SYS-01
**Success Criteria** (what must be TRUE):
  1. WiFi monitor mode can be enabled on external USB adapter (verified with iwconfig)
  2. Packet injection functional on external USB adapter (verified with aireplay-ng -9)
  3. USB HID gadget functional — device emulates keyboard when connected to target via USB
  4. DuckyScript payloads execute successfully via NetHunter HID interface
  5. Bluetooth tools (hcitool scan, BadBT keyboard emulation) work from chroot
  6. Kernel boots with SELinux enforcing mode and Magisk 25+ policy exceptions applied
**Plans**: TBD

Plans:
- [x] 02-01 build kernel + ath9k modules
- [x] 02-02 flash (base ROM moved to crDroid 14)
- [x] 02-03 Magisk module + NetHunter 2026.3
- [x] 02-04 verify WiFi/HID/BT (`scripts/verify_wifi_bt.sh`)

### Phase 3: External WiFi Drivers
**Goal**: External USB WiFi adapters recognized and functional for pentesting
**Depends on**: Phase 2
**Requirements**: WIFI-03, WIFI-04, SYS-03
**Success Criteria** (what must be TRUE):
  1. TL-WN722N v1 (Atheros AR9271) recognized and ath9k_htc driver loaded successfully
  2. TL-WN722N v2/v3 (Realtek RTL8188EUS) recognized and rtl8188eus driver loaded successfully
  3. USB OTG functional for connecting external WiFi adapters and peripherals
  4. All WiFi adapters tested in monitor mode and packet injection verified individually
**Plans**: TBD

Plans:
- [ ] 03-01: TBD

### Phase 4: System Integration
**Goal**: Complete flashable NetHunter package with kalifs chroot and all attack vectors working
**Depends on**: Phase 3
**Requirements**: NH-01, NH-02, SYS-02, SYS-04, SYS-05
**Success Criteria** (what must be TRUE):
  1. AnyKernel3 flashable ZIP packages kernel image and all modules correctly for OrangeFox
  2. Kalifs chroot mounts at /data/local/nhsystem/kalifs/ and Kali tools execute correctly
  3. Internal WiFi functional for basic connectivity after custom kernel flash
  4. USB Ethernet gadget (RNDIS/NCM) functional — device usable as network gateway
  5. Advanced netfilter/iptables rules functional for MITM operations (mitmproxy, bettercap)
**Plans**: TBD

Plans:
- [ ] 04-01: TBD

## Progress

**Execution Order:**
Phases execute in numeric order: 1 → 2 → 3 → 4

**REVISED STATUS (2026-04-17):**

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. Kernel Foundation | 1/3 | ✅ ROM installed (LOS 17.1) | 01-01 (2026-02-08) |
| 2. NetHunter Core | TBD | ✅ NetHunter installed | Testing attack vectors |
| 3. External WiFi Drivers | TBD | In progress | Need testing |
| 4. System Integration | TBD | Not started | - |
