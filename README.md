# Yuzuki Avaota-A1 — Linux Guide & Toolkit

Hardware-verified specifications, quick-start guides, benchmarks, and userspace tooling for running mainline Linux / Armbian on the **Yuzuki Avaota-A1** (Allwinner A527/T527, `sun55i`).

Kernel and devicetree fixes belong upstream in `armbian/build` and mainline Linux; this repository covers accurate documentation, setup guides, side-by-side Vulkan 1.3 (PanVK), chip speed-binning, and opt-in local extras.

---

## Features & Verified Specifications (PCB v1.5)

### SoC & Core
- **SoC:** Allwinner A527 (`SID 0x00 = 0xff10`, `sun55i` family; board DT compatible `allwinner,sun55i-t527`)
- **CPU:** Octa-core ARM Cortex-A55 (64-bit, ARMv8-A with AES/SHA2 crypto extensions)
  - 4x little cores up to **1.416 GHz** (1.008 GHz on lower speed bins)
  - 4x big cores up to **1.800 GHz** (1.584 GHz on lower speed bins)
- **Co-Processor:** Embedded 32-bit RISC-V XuanTie E906 @ 200 MHz
- **GPU:** Arm **Mali-G57 MC1** (Valhall v9, Job Manager, ID `0x9091`)
  - Open-source **Panfrost** driver (OpenGL 3.1 / OpenGL ES 3.1 in stock Armbian Mesa)
  - **Vulkan 1.3** via side-by-side community PanVK build ([guide](docs/vulkan-panvk.md))
  - Clocks: **150–600 MHz** universal OPP table at fixed `920 mV` (`AXP717 DCDC2`); factory-binned chips support up to **696–744 MHz**
- **NPU:** Fused off in retail A527 (`0xff10`) silicon. Only T527 (`0x5f10`) silicon includes the 2 TOPS VIP9000 NPU.

### Memory & Storage
- **RAM:** 4 GB LPDDR4 (2 GB variant also listed in vendor docs)
- **eMMC:** 32 GB onboard eMMC (HS200 8-bit @ 150 MHz, ~86 MB/s read / ~88 MB/s write)
- **microSD:** Bootable microSD slot (fixed 3.3 V signaling rail — standard High Speed only, no UHS-I)
- **SPI NOR:** 16 MB (128 Mbit) onboard XSPI NOR flash

### Networking & Wireless
- **Ethernet:** Dual Gigabit Ethernet (`end0` and `end1`, 10/100/1000 Mbps)
- **Wi-Fi / Bluetooth:** AIC8800D80 Wi-Fi 6 (2.4 GHz + 5 GHz) + Bluetooth 5.x combo module (single shared antenna; use 5 GHz Wi-Fi if running Bluetooth audio)

### Video, Audio & I/O
- **Video Output:** HDMI 2.0, DisplayPort, onboard SPI LCD (`st7789v`), MIPI-DSI / parallel RGB header (FPC1)
- **Camera:** MIPI-CSI connector (FPC2)
- **Audio:** 3.5 mm jack
- **USB:** 1x USB-A 3.0 Host (top blue port), 1x USB-A 2.0 Host, 1x USB-C OTG
- **Expansion:** 40-pin GPIO header (I2C, SPI, UART, PWM; note UART0-TX is **PB9**, UART0-RX is **PB10**), CAN, IR receiver, user buttons, RGB LEDs
- **PCIe:** None broken out on this board

### Power
- **Input:** 12 V DC, 2 A–3 A via 5.5 x 2.1 mm center-positive barrel jack
- **PMIC:** AXP717 + AXP323

> **Note on Pine64 product page discrepancies:** Official listings mention "Quad-core", "Mali G56", "Mali-G57 @ 850 MHz", and "PCI-e". The retail board is actually **octa-core Cortex-A55**, **Mali-G57 MC1** (Allwinner max 600–744 MHz by bin, not 850 MHz), and has no PCIe slot.

---

## Documentation

| Guide | What's inside |
|---|---|
| [Quick-Start Guide](docs/quickstart.md) | Flash Armbian, serial console & SSH, install to eMMC, verify CPU/USB/GPU |
| [Hardware & Kernel Status](docs/hardware-status.md) | What works out of the box in Armbian `sunxi-7.4`, pending PRs, and hardware quirks |
| [Vulkan 1.3 (PanVK) on Mali-G57](docs/vulkan-panvk.md) | Side-by-side Vulkan 1.3 setup without touching system Mesa |
| [Chip Speed-Binning & GPU Clocks](docs/speedbin-and-gpu.md) | Read your factory efuse bin (`avaota-speedbin.sh`) and optional 696 MHz setup |
| [Benchmarks (vs. Pi 4 & Pi 5)](docs/benchmarks.md) | CPU, AES crypto, memory, eMMC, Ethernet, and GPU results |
| [Technical Research Notes](docs/research/) | Deep-dive engineering notes on GPU `ccu_maskdiv`, CPU DVFS, and Wi-Fi/BT coex |

---

## Toolkit

| Directory | Purpose |
|---|---|
| [`panvk-g57/`](panvk-g57/) | Cross-build scripts for `ut-slayer/mesa-panvk-g57`, `run-vulkan.sh` ICD wrapper, and compute/graphics smoke tests |
| [`speedbin/`](speedbin/) | Read-only `avaota-speedbin.sh` efuse speed-grade checker |
| [`gpu696/`](gpu696/) | Opt-in bin-gated 696 MHz kernel module + systemd service (for approved bins at >= 920 mV) |
