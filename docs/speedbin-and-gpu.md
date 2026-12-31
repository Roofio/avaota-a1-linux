# Chip Speed-Binning & GPU Clocks

Every Allwinner A523/A527/T527 chip has a factory speed grade ("bin") burned into its SID efuse (`0x03006000`, offset `0x48`, plus market ID at offset `0x00`).

## 1. Check Your Chip's Grade (Read-Only)

Run [`speedbin/avaota-speedbin.sh`](../speedbin/avaota-speedbin.sh) on the board. It never modifies any setting:

```bash
sudo sh speedbin/avaota-speedbin.sh
```

It reports:
- Raw `SID 0x00` (market ID: `0xff10` = A527, `0x5f10` = T527) and `SID 0x48` (original + replacement grade code).
- Approved CPU max clocks (`policy0` little cores: 1008 or 1416 MHz; `policy4` big cores: 1584 or 1800 MHz).
- Measured `vdd-gpu-sys` voltage (fixed `920 mV` on Avaota-A1) and Allwinner-approved GPU max clock:

| GPU Bin | Approved Max @ 920 mV | Notes |
|---|---|---|
| Bin `0` | **600 MHz** | Universal baseline |
| Bins `1, 2, 3, 5, 21, 31` | **696 MHz** | Most retail A527 boards (bin 1) |
| Bin `4` | **744 MHz** | Highest factory bin |

## 2. Universal GPU DVFS (150–600 MHz)

The kernel GPU clock fix (pending Armbian `sunxi-7.4` PR) switches the A523 GPU clock from a broken linear divider to a cycle-masking divider (`ccu_maskdiv`) and enables 5 safe universal OPPs at `920 mV`:

| OPP | Clock Source | Measured (Mali Cycle Counter) | `gpubench` (1080p) |
|---|---|---|---|
| 150 MHz | `pll-periph0-200M` (`M=4`) | 150.0 MHz | 3.65 fps |
| 200 MHz | `pll-periph0-200M` (`M=0`) | 200.0 MHz | 4.86 fps |
| 300 MHz | `pll-periph0-300M` (`M=0`) | 300.0 MHz | 7.28 fps |
| 400 MHz | `pll-periph0-400M` (`M=0`) | 400.0 MHz | 9.71 fps |
| 600 MHz | `pll-periph0-600M` (`M=0`) | 600.1 MHz | 14.50 fps |

Thermal cooling throttles the GPU at **90 °C** with **2 °C hysteresis** (releasing below 88 °C).

## 3. Optional 696 MHz Mode (`gpu696/`)

696 MHz is intentionally left out of the universal Armbian PR because it requires efuse bin checking and programming `pll-gpu` with `N=58, P=2` (`N >= 50` vendor constraint).

If `avaota-speedbin.sh` confirms your chip is approved for 696 MHz at 920 mV, see [`gpu696/README.md`](../gpu696/README.md) for the opt-in out-of-tree module and grade-gated systemd service (~16.8 fps in `gpubench`, +16% over 600 MHz).
