# FEATURES.md — NetHunter Android 13 Feature Analysis

## Executive Summary

A complete Kali NetHunter port requires 7 table-stakes features, 4 differentiators, and must explicitly avoid 3 anti-features. Critical gap found: Bluetooth attack support (`CONFIG_BT_BNEP`, `CONFIG_BT_HIDP`) is **disabled** in the current Android 10 defconfig — this explains previous BT attack failures.

---

## Table Stakes (Must Have — Port Is Useless Without These)

### 1. WiFi Monitor Mode & Packet Injection
**Complexity**: HIGH kernel, MEDIUM userspace, HIGH Android 13 risk
**Description**: Put WiFi interfaces into monitor mode for passive sniffing and active packet injection. Foundation for 70%+ of NetHunter tools.

**Kernel configs required**:
- `CONFIG_MAC80211=y` — WiFi stack
- `CONFIG_CFG80211=y` — Wireless configuration API
- `CONFIG_CFG80211_WEXT=y` — Wireless extensions compatibility (monitor mode)
- `CONFIG_PACKET=y` — Raw packet access
- `CONFIG_NET_NS=y` — Network namespaces

**Patches needed**: `add-wifi-injection-4.04.patch` (needs rebase for 4.14/4.19)

**Userspace tools**: aircrack-ng, airmon-ng, airodump-ng, Kismet, Wireshark (via kalifs)

**Dependencies**: External USB WiFi adapter support (internal ATH10K crashes in monitor mode)

---

### 2. HID Attacks (BadUSB / DuckyScript)
**Complexity**: MEDIUM kernel, LOW userspace, MEDIUM Android 13 risk
**Description**: Emulate USB keyboard/mouse when connected to target computer. Signature NetHunter feature — #1 reason users choose NetHunter over rootless alternatives.

**Kernel configs required**:
- `CONFIG_USB_CONFIGFS=y` — USB gadget configfs
- `CONFIG_USB_CONFIGFS_F_HID=y` — HID function
- `CONFIG_USB_F_HID=m` — HID gadget module
- `CONFIG_USB_GADGET=y` — USB gadget framework
- `CONFIG_USB_G_ANDROID=y` — Android USB gadget

**Patches needed**: HID keyboard/mouse descriptor additions to configfs

**Userspace**: NetHunter app DuckyScript engine, `/config/usb_gadget/g1/functions/hid.usb0`

**Android 13 risk**: USB gadget configfs paths may change (`/config/usb_gadget/g1/`)

---

### 3. Bluetooth Attacks (BadBT / RFCOMM)
**Complexity**: MEDIUM kernel, MEDIUM userspace, MEDIUM Android 13 risk
**Description**: Bluetooth reconnaissance, BadBT keyboard emulation, RFCOMM shells, BLE fuzzing.

**CRITICAL GAP**: Current Android 10 defconfig has these **DISABLED**:
- `CONFIG_BT_BNEP` — Bluetooth Network Encapsulation Protocol
- `CONFIG_BT_HIDP` — Bluetooth HID Protocol

This is why BT attacks failed in previous attempts!

**Kernel configs required**:
- `CONFIG_BT=y` — Bluetooth subsystem
- `CONFIG_BT_BREDR=y` — Bluetooth BR/EDR (classic)
- `CONFIG_BT_RFCOMM=y` — RFCOMM protocol
- `CONFIG_BT_RFCOMM_TTY=y` — RFCOMM TTY support
- `CONFIG_BT_BNEP=y` — **MUST ENABLE** (was disabled)
- `CONFIG_BT_HIDP=y` — **MUST ENABLE** (was disabled)
- `CONFIG_BT_LE=y` — Bluetooth Low Energy
- `CONFIG_BT_HCIUART=y` — HCI UART transport

**Userspace tools**: hcitool, bluetoothctl, btscanner, spooftooph, blueranger (via kalifs)

**Hardware**: Qualcomm QCA6174 internal BT chip

---

### 4. External USB WiFi Adapter Support
**Complexity**: MEDIUM kernel, LOW userspace, LOW Android 13 risk
**Description**: Driver support for popular pentesting USB WiFi adapters via OTG. Primary WiFi attack method since internal ATH10K is unstable.

**Kernel configs required**:
- `CONFIG_USB=y` — USB support
- `CONFIG_USB_OTG=y` — USB On-The-Go
- `CONFIG_RTL8188EU=m` — Realtek RTL8188EUS (TL-WN722N v2/v3)
- `CONFIG_ATH9K_HTC=y` — Atheros AR9271 (TL-WN722N v1)
- `CONFIG_RT2800USB=y` — Ralink RT2800 USB
- `CONFIG_RTL8812AU=m` — Realtek RTL8812AU (5GHz, Alfa AWUS036ACH)

**Driver sources**:
- RTL8188EUS: `github.com/aircrack-ng/rtl8188eus` (supports 4.14+)
- RTL8812AU: `github.com/aircrack-ng/rtl8812au` (supports 4.14+)
- ath9k_htc: In-tree (mainline kernel)

**Note**: RTL8188EU currently built-in instead of module — should be module (`=m`) for flexibility

---

### 5. Chroot Environment (Kalifs)
**Complexity**: LOW kernel, HIGH userspace, MEDIUM Android 13 risk
**Description**: Full Kali Linux ARM64 filesystem mounted as chroot. NetHunter IS the chroot — without it, you just have a kernel with no tools.

**Kernel configs required**:
- `CONFIG_NAMESPACES=y` — Namespace support
- `CONFIG_IPC_NS=y` — IPC namespaces
- `CONFIG_NET_NS=y` — Network namespaces
- `CONFIG_PID_NS=y` — PID namespaces
- `CONFIG_OVERLAY_FS=y` — OverlayFS (for Magisk)
- `CONFIG_EXT4_FS=y` — ext4 filesystem
- `CONFIG_FUSE_FS=y` — FUSE (for bind mounts)

**Userspace**: kalifs rootfs at `/data/local/nhsystem/kalifs/`, bind mounts to `/sdcard`

**Android 13 risk**: Scoped storage may impact file access from chroot

---

### 6. Packet Capture & Sniffing
**Complexity**: LOW kernel, LOW userspace, LOW Android 13 risk
**Description**: Raw packet capture for network analysis and MITM attacks.

**Kernel configs required**:
- `CONFIG_PACKET=y` — Packet socket
- `CONFIG_NETFILTER=y` — Network filtering
- `CONFIG_TUN=y` — TUN/TAP device
- `CONFIG_BRIDGE=y` — Network bridge (for MITM)

**Userspace tools**: tcpdump, Wireshark/tshark, nmap (via kalifs)

---

### 7. Root Access (Magisk Compatibility)
**Complexity**: HIGH kernel, LOW userspace, HIGH Android 13 risk
**Description**: Foundation for every other feature. Must preserve Magisk root after kernel flash.

**Kernel configs required**:
- `CONFIG_MODULES=y` — Loadable module support
- `CONFIG_OVERLAY_FS=y` — OverlayFS (Magisk mounting)
- `CONFIG_MODVERSIONS=n` — Disable module versioning (Magisk compatibility)

**Android 13 risk**: Magisk 25+ required for Android 13 compatibility, SELinux policy injection mechanism changed

---

## Differentiators (Competitive Advantages)

### 8. NFS Network Booting
**Complexity**: LOW
**Config**: `CONFIG_NFS_FS=y`, `CONFIG_NFS_V3=y`, `CONFIG_NFS_V4=y`
**Value**: Share kalifs across multiple devices, remote filesystem access

### 9. Advanced Netfilter (MITM)
**Complexity**: MEDIUM
**Configs**: `CONFIG_IP_NF_IPTABLES=y`, `CONFIG_IP_NF_NAT=y`, `CONFIG_IP_NF_FILTER=y`, `CONFIG_NF_NAT_MASQUERADE_IPV4=y`
**Value**: Full iptables for mitmproxy, bettercap, ettercap, ARP spoofing

### 10. USB Ethernet Gadget (RNDIS/NCM)
**Complexity**: LOW
**Configs**: `CONFIG_USB_CONFIGFS_RNDIS=y`, `CONFIG_USB_CONFIGFS_NCM=y`
**Value**: Use phone as network gateway, MITM via USB connection

### 11. Custom Kernel Optimizations
**Complexity**: LOW
**Configs**: CPU governor tuning, I/O scheduler optimization, memory management
**Value**: Better performance during intensive pentesting operations

---

## Anti-Features (Deliberately NOT Built)

### 12. Secure Boot / dm-verity
**Why NOT**: Completely incompatible with custom kernels. Must be disabled for NetHunter to work. vbmeta must be flashed with `--disable-verity --disable-verification`.

### 13. Full Android 13 Security Model
**Why NOT**: SELinux enforcing mode blocks monitor mode, chroot operations, USB gadget manipulation. NetHunter requires permissive or custom policy exceptions via Magisk.

### 14. OTA Updates
**Why NOT**: Custom kernel blocks OTA updates. All updates must be manual (re-flash ROM + kernel). This is expected for a dedicated lab device.

---

## Feature Dependency Tree

```
Root Access (Magisk)
  ├── Chroot Environment (kalifs)
  │     ├── WiFi Monitor Mode tools (aircrack-ng)
  │     ├── Bluetooth Attack tools (hcitool)
  │     ├── Packet Capture tools (tcpdump)
  │     └── MITM tools (bettercap)
  ├── HID Attacks (USB gadget — kernel-level)
  ├── USB Ethernet Gadget (kernel-level)
  └── External WiFi Adapter drivers (kernel modules)
        └── WiFi Monitor Mode & Injection
```

---

## Build Priority Order

1. **Root Access** — foundation, validate Magisk survives kernel flash
2. **Chroot Environment** — validate kalifs mounts and tools run
3. **Packet Capture** — low-risk validation of kernel networking
4. **External USB WiFi** — bypass internal WiFi issues
5. **WiFi Monitor Mode** — high complexity, needs drivers working first
6. **HID Attacks** — signature feature, USB gadget configfs
7. **Bluetooth Attacks** — fix BT_BNEP/BT_HIDP gap
8. **USB Ethernet, MITM, NFS** — differentiators, build last

---

## Validation Checklist Per Feature

| Feature | Validation Command | Expected Result |
|---------|-------------------|-----------------|
| Root | `adb shell su -c id` | `uid=0(root)` |
| Chroot | `adb shell su -c "chroot /data/local/nhsystem/kalifs/ uname -a"` | Kali Linux |
| Packet capture | `adb shell su -c "tcpdump -i wlan0 -c 5"` | Captures packets |
| USB WiFi | `adb shell su -c "lsmod \| grep 8188"` | Module loaded |
| Monitor mode | `adb shell su -c "airmon-ng start wlan1"` | Monitor interface created |
| HID | `ls /config/usb_gadget/g1/functions/hid.usb0` | Directory exists |
| Bluetooth | `adb shell su -c "hcitool scan"` | Discovers devices |
| USB Ethernet | `adb shell su -c "ifconfig rndis0"` | Interface exists |

---
*Features research: 2026-02-08*
