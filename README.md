# Yuzuki Avaota-A1 — Linux Quick-Start Guide & Toolkit

Community-verified Linux (Armbian) quick-start documentation, hardware notes, benchmarks, and userspace tooling for the **Yuzuki Avaota-A1** (Allwinner A527/T527, `sun55i`, Mali-G57 MC1).

Kernel and devicetree fixes (CPU DVFS, USB3, GPU `ccu_maskdiv` clock model, universal 150–600 MHz GPU OPPs, and thermal cooling) are submitted upstream to `armbian/build` and mainline Linux. This repository holds the **quick-start guides, hardware reference, side-by-side Vulkan 1.3 (PanVK) kit, efuse speed-grade tool, and opt-in local extras**.

---

## Verified Hardware Baseline (PCB v1.5)

| Component | Verified Hardware |
|---|---|
| SoC | Allwinner A527 (`SID 0x00 = 0xff10`, `sun55i` family) — **8x Cortex-A55** (4x little up to 1416 MHz, 4x big up to 1800 MHz). Retail A527 units have the NPU fused off; only T527 (`0x5f10`) units have the 2 TOPS NPU. |
| GPU | **Arm Mali-G57 MC1** (Valhall v9, Job Manager, `id 0x9091`), `panfrost` driver, fixed `920 mV` (`AXP717 DCDC2`). Universal OPPs: 150–600 MHz (higher bins up to 696–744 MHz by efuse). |
| Memory & Storage | 4 GB LPDDR4, 32 GB eMMC, microSD slot (fixed 3.3 V rail — no UHS-I). |
| Networking | 2x Gigabit Ethernet (`end0`, `end1`), AIC8800D80 Wi-Fi 6 + Bluetooth 5.x combo (shared antenna; use 5 GHz Wi-Fi when using BT audio). |
| Video & I/O | HDMI 2.0, DisplayPort, onboard SPI LCD (`st7789v`), USB-A 3.0 (top), USB-A 2.0, USB-C OTG, 40-pin header, MIPI-CSI, parallel RGB, IR, CAN. |
| Power | 12 V 2 A barrel jack (5.5 x 2.1 mm, center-positive). |

---

## Quick-Start Guides (`docs/`)

Start here if you just unboxed an Avaota-A1:

1. [Getting Started with Armbian (microSD + Serial Console)](docs/01-getting-started.md)
2. [Connecting over SSH](docs/02-ssh.md)
3. [eMMC — Check, Back Up, and Install](docs/04-emmc.md)
4. [CPU Frequency Scaling](docs/03-cpu-frequency-scaling.md)
5. [Ethernet Ports (`end0` and `end1`)](docs/06-ethernet.md)
6. [Bluetooth Audio & 2.4 GHz Wi-Fi Notes](docs/05-bluetooth-audio.md)
7. [Top USB-A 3.0 Port](docs/07-usb-top-port.md)
8. [Check Your Chip's Factory Speed Grade](docs/10-check-your-chip-grade.md)
9. [Upgrading to Kernel 7.4 (with Fallback)](docs/09-upgrade-to-7.4.md)
10. [Keeping `apt` Updates from Overwriting a Custom Kernel](docs/11-keeping-apt-safe.md)
11. [Rebuilding the Kernel with Local Patches](docs/12-rebuild-kernel-with-our-patches.md)
12. [Vulkan 1.3 (PanVK) on Mali-G57](docs/13-vulkan.md)
13. [Benchmarks (vs. Raspberry Pi 4 & Pi 5)](docs/08-benchmarks.md)
14. [Project Roadmap](docs/00-roadmap.md)

Deep-dive technical notes:
- [GPU DVFS & `ccu_maskdiv` Research](docs/research-gpu-dvfs.md)
- [CPU DVFS Research](docs/research-cpufreq.md)
- [AIC8800 Wi-Fi / Bluetooth Coexistence Research](docs/research-bt-coex.md)

---

## Toolkit & Extras

| Directory | What it provides |
|---|---|
| [`panvk-g57/`](panvk-g57/) | Side-by-side Mesa PanVK Vulkan 1.3 cross-build scripts (`ut-slayer/mesa-panvk-g57`), `run-vulkan.sh` ICD wrapper, and compute/graphics smoke tests. Leaves stock Armbian Mesa/Panfrost untouched. |
| [`speedbin/`](speedbin/) | Read-only `avaota-speedbin.sh` efuse inspector reporting factory CPU/GPU speed bins, `vdd-gpu-sys` voltage, and Allwinner-approved max clocks. |
| [`gpu696/`](gpu696/) | Opt-in out-of-tree module (`gpu696.ko`) and grade-gated systemd service for 696 MHz on bin-approved chips (`1, 2, 3, 4, 5, 21, 31` at >= 920 mV). |
