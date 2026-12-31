# Benchmarks (Avaota-A1 vs. Raspberry Pi 4 & Pi 5)

Measured on a **Yuzuki Avaota-A1** (4 GB RAM / 32 GB eMMC, Allwinner A527 8x Cortex-A55, `ondemand` governor, no heatsink/fan) running Armbian trixie. Raspberry Pi 4 (1.8 GHz) and Pi 5 (2.4 GHz) reference numbers are from `sbc-bench`, `sbc.compare`, and `leoncode.co.uk`.

## Summary

| Benchmark (higher is better) | Avaota-A1 | Raspberry Pi 4 | Raspberry Pi 5 |
|---|---:|---:|---:|
| **7-Zip** all cores (MIPS) | **8,328** | 5,640 | 11,830 |
| **7-Zip** 1 thread (MIPS) | **1,906** | 1,752 | 3,305 |
| **sysbench CPU** all cores (events/s) | **5,887** (8T) | 5,901 (4T) | 10,945 (4T) |
| **sysbench CPU** 1 thread (events/s) | **811** | 1,478 | 2,738 |
| **OpenSSL AES-256-CBC** 16K 1T (KB/s) | **837,563** | 36,258 | 1,368,097 |
| **tinymembench memcpy** (MB/s) | **2,848** | 2,578 | 6,025 |
| **tinymembench memset** (MB/s) | **4,161** | 3,115 | 9,985 |
| **Storage seq read** (MB/s) | **85.9** (eMMC) | 45.2 (microSD) | 87.5 (microSD) |
| **Storage seq write** (MB/s) | **88.5** (eMMC) | 38.6 (microSD) | 70.1 (microSD) |
| **Storage random 4K read** (IOPS) | **5,325** (eMMC) | 4,188 (microSD) | 5,643 (microSD) |
| **Gigabit Ethernet `iperf3`** (Mbps) | **766–921*** | 941 | 941 |

\*Ethernet throughput measured with GMAC IRQs moved off `CPU0` onto big cores (`CPU4`/`CPU5`).

## Takeaways

- **Multi-core CPU:** Lands squarely between the Pi 4 and Pi 5 (~1.5x Pi 4 and ~70% of Pi 5 in 7-Zip).
- **Crypto (AES/SHA2):** Hardware ARMv8 crypto extensions make AES-256 ~23x faster than a Pi 4.
- **Storage:** Onboard HS200 eMMC matches Pi 5 microSD reads and beats it on sequential/random writes (7,960 4K write IOPS).
- **GPU (Mali-G57 MC1):** `gpubench` (1080p 64-iter fractal shader) scales cleanly from `3.65 fps` @ 150 MHz → `14.50 fps` @ 600 MHz → `16.85 fps` @ 696 MHz. Headless `vkmark` (PanVK Vulkan 1.3) scores **1324**.
- **Thermals:** Bare board idles near ~58–60 °C and throttles under sustained all-core load (95 °C CPU / 90 °C GPU). Adding a heatsink will improve sustained multi-core scores.

## Reproduce

```bash
sudo apt install 7zip sysbench tinymembench fio iperf3
7z b
7z b -mmt1
sysbench cpu --threads=8 --time=60 run
openssl speed -elapsed -evp aes-256-cbc
tinymembench
```
