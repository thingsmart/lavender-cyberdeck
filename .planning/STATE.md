---
gsd_state_version: 1.0
milestone: v1.0
milestone_name: milestone
status: executing
stopped_at: Reproducibility pass 2026-12-03 (kernel = pinned base + patches/kernel, built in case-sensitive Docker volumes; legacy/ cleanup; docs/REBUILD-FROM-ZERO.md). BT-03 on hold (needs BT 4.0+ dongle). Next: flash rebuilt kernel + module, verify 0 FAIL; then NH-02 / SYS-04/05 / Phase 3
last_updated: "2026-12-03T12:00:00.000Z"
last_activity: 2026-12-03 -- kernel build moved to Docker volumes (case-sensitive): netfilter TCPMSS/DSCP/HL/TTL restored; 5 patches in patches/kernel
progress:
  total_phases: 4
  completed_phases: 1
  total_plans: 3
  completed_plans: 3
  percent: 25
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-02-08)

**Core value:** Every NetHunter attack vector must work out of the box after flashing — WiFi monitor mode, HID attacks, Bluetooth attacks, and external USB adapter support.
**Current focus:** stabilization and reproducibility (crDroid 14 base); then remaining requirements

## Current Position

Phase: 02 (nethunter-core)
Plan: phase 2 — 4 of 4 complete
Status: Phase 2 complete — crDroid 14 + kernel 4.19.325 + NetHunter 2026.3; WiFi USB, HID, BT (dongle) verified; verify_wifi_bt.sh 0 FAIL
Last activity: 2026-12-01 -- see 02-02-SUMMARY.md (base ROM changed from LOS 17.1)

Progress: [█████░░░░░] 50% (2 of 4 phases)

## Performance Metrics

**Velocity:**

- Total plans completed: 1
- Average duration: 9 min
- Total execution time: 0.15 hours

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 01-kernel-foundation | 1/3 | 9 min | 9 min |

**Recent Trend:**

- Last 5 plans: 01-01 (9 min)
- Trend: First plan completed

*Updated after each plan completion*

## Accumulated Context

### Major Change: ROM Base

**Changed from:** LineageOS 20 (Android 13) → NOT AVAILABLE for lavender
**Changed to:** LineageOS 17.1 (Android 10) → INSTALLED and working
**Reason:** LOS 20 never existed for lavender; LOS 17.1 is the last official LineageOS version

### Decisions

Decisions are logged in PROJECT.md Key Decisions table.
Recent decisions affecting current work:

- Target Android 10 / LOS 17.1 instead of LOS 20 — LOS 20 unavailable for lavender
- NetHunter installed on LOS 17.1 base — Kali NetHunter 2024.1 generic package works
- Using LOS 17.1 kernel 4.4 (not 4.19) for compatibility

**Plan 01-01 decisions (still valid):**

- Use pix106 community kernel as primary source (LineageOS official discontinued)
- Use Clang 14 from Ubuntu repos instead of AOSP prebuilts (simpler Docker setup)
- Separate output directory (out-los20) to avoid conflicts with Android 10 builds

### Pending Todos

- [ ] Verify WiFi monitor mode works (external USB adapter)
- [ ] Verify HID attacks work (USB Rubber Ducky)
- [ ] Verify Bluetooth attacks work (BadBT)
- [ ] Fix NetHunter Store signature verification
- [ ] Fix apt errors (cron-daemon-common)

### Blockers/Concerns

**RESOLVED:**

- ✅ LineageOS 20 kernel source availability — RESOLVED via pix106 community kernel (4.19.325)
- ✅ ROM availability — RESOLVED: LOS 17.1 installed

**Current concerns:**

- LOS 17.1 kernel (4.4) may not support all NetHunter features compared to 4.19
- Bluetooth configs (BNEP, HIDP) need verification in 4.4 kernel
- External WiFi adapter drivers need testing

## Session Continuity

Last session: 2026-12-01
Stopped at: Phase 2 complete. persist.adb.tcp.port removed (ADB USB only). Next: Phase 3 or NH-02 single ZIP
Resume file: None
