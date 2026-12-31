# Hardware & Kernel Status (`sunxi-7.4`)

Status of Yuzuki Avaota-A1 hardware on **Armbian `sunxi-7.4` (edge)**.

| Subsystem | Status | Notes |
|---|---|---|
| **CPU DVFS (8x Cortex-A55)** | **Merged in Armbian `main`** | Up to 1416 MHz (little) / 1800 MHz (big) via efuse speed-binning (`sun50i-cpufreq-nvmem`) with 95/100 °C thermal throttling. Included in new `sunxi-7.4` builds. |
| **USB 3.0 Top Port** | **Merged in Armbian `main`** | `arm64-dts-sun55i-t527-avaota-a1-enable-usb3.patch`. Works at 5 Gbps (SuperSpeed) and 480 Mbps. |
| **GPU OpenGL / ES (Panfrost)** | **Working** | Mali-G57 MC1 (`id 0x9091`), `panfrost` 1.7.0, OpenGL 3.1 / OpenGL ES 3.1 in stock Armbian Mesa. |
| **GPU DVFS (150–600 MHz) & Thermal** | **PR ready (not yet merged)** | Fixes the `ccu_maskdiv` fractional divider bug, adds universal 150–600 MHz OPP table at 920 mV, and maps 90 °C GPU thermal cooling (2 °C hysteresis). Until merged, stock kernels stay fixed at 432 MHz. |
| **GPU Vulkan 1.3 (PanVK)** | **Working (side-by-side)** | Upstream Mesa rejects Valhall v9; use [`panvk-g57/`](../panvk-g57/) for side-by-side Vulkan 1.3. |
| **eMMC (32 GB)** | **Working** | HS200 8-bit @ 150 MHz (~86 MB/s read, ~88 MB/s write, ~5,300 4K read IOPS). |
| **microSD** | **Working (High Speed only)** | Fixed 3.3 V rail prevents UHS-I voltage switching (hardware design). |
| **Gigabit Ethernet (`end1` / `end0`)** | **Working** | Reaches ~855–921 Mbps with IRQ affinity moved off `CPU0`. |
| **Wi-Fi 6 & Bluetooth (AIC8800D80)** | **Working (5 GHz recommended)** | 5 GHz Wi-Fi is stable; BT A2DP audio heavily degrades 2.4 GHz Wi-Fi due to shared antenna. |
| **Onboard SPI LCD (`st7789v`)** | **Working** | Enabled in Armbian `sunxi-7.4` (`fb_st7789v`). |
| **NPU (VIP9000)** | **Fused off on A527** | Retail Pine64 A527 (`0xff10`) silicon has the NPU fused off (ID registers read `0x00000000`). Only T527 (`0x5f10`) units have a functional NPU. |
| **HDMI / DP / Audio / CSI / CAN / OTG** | **Untested / WIP** | Contributions and test reports welcome. |

## Known Hardware Quirks

1. **Noisy `sun20i-ppu` `sync_state` warning for NPU:** Because retail A527 silicon lacks the NPU, leaving `&npu` enabled in DT keeps the power controller from completing `sync_state`. Disabling `&npu` in the board DT fixes it (with an overlay available for T527 units).
2. **Bluetooth + 2.4 GHz Wi-Fi coexistence:** Active Bluetooth audio causes severe packet loss on 2.4 GHz Wi-Fi. Connect to a 5 GHz SSID when using Bluetooth audio (see [research-bt-coex.md](research/research-bt-coex.md)).
3. **Ethernet IRQ bottleneck on `CPU0`:** By default, both GMAC interrupts land on `CPU0` (a little core), capping throughput around ~200 Mbps. Pinning the GMAC IRQs to `CPU4`/`CPU5` (big cores) unlocks near-line-rate Gigabit.
