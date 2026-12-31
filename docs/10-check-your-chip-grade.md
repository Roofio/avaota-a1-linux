# Check your chip's speed grade (Avaota-A1)

Every Allwinner A523/A527/T527 chip gets a **speed grade** (also called a "speed bin") burned in at the
factory. Allwinner tests each chip and records how fast it can safely run. This page explains what that
grade means and gives a small read-only script, `tools/avaota-speedbin.sh`, that shows your board's grade
and the maximum CPU and GPU speeds Allwinner approves for it.

Written Dec 29, 2026. Tested on one Avaota-A1 (4GB/32GB) running Armbian trixie, kernel 7.4.0-edge-sunxi64.

## What is a speed grade?

Chips that come off the same production line are not all identical. Some can run faster at a given voltage
than others. At the factory, Allwinner tests each chip and stores a small code in its **efuse** (one-time
programmable memory, also called the SID). Software reads that code and picks the matching row of
Allwinner's speed/voltage tables.

- The code lives at SID offset **0x48**. Bits [11:4] hold the original code. Bits [19:12] hold a
  replacement code, which is used instead when it is not zero.
- The **CPU** and the **GPU** read the same code, but they translate it differently, so a chip can be
  "CPU speed0" and "GPU bin 1" at the same time.

Knowing your grade tells you the fastest speed the maker approves. Running faster than that is
**overclocking**.

## How to run it

The script only reads. It never changes anything.

Copy `tools/avaota-speedbin.sh` to the board (for example with `scp`), then on the board:

```
sh avaota-speedbin.sh
```

On the tested Armbian kernel the efuse file is readable by normal users, so `sudo` is not needed (`sudo sh avaota-speedbin.sh` gives the same result). If the efuse cannot be read, the script still shows the
kernel's current limits and temperatures, but the grade shows as "unknown".

Later, once the script is published, it could be run directly like this (placeholder URL):

```
curl -fsSL https://example.invalid/avaota-speedbin.sh | sh
```

Only pipe a download into a shell if you trust where it comes from. Downloading it first and reading it
is safer.

### Where the script reads the efuse from

1. First choice: the kernel's nvmem file, `/sys/bus/nvmem/devices/sunxi-sid0/nvmem`. This is the normal case on Armbian.
2. Fallback: if that file is missing, and `devmem` or `busybox devmem` is installed, it reads the SID memory
   window directly (0x03006248 for offset 0x48). This is also read-only.

The output says which one it used.

## Sample output (David's board, Dec 29, 2026)

```
=== Avaota-A1 / Allwinner A523-A527-T527 chip speed grade check ===
This script only reads. It does not change anything.

Board:  yuzukihd,avaota-a1 allwinner,sun55i-t527 
Kernel: 7.4.0-edge-sunxi64

--- Factory grade (efuse) ---
Read from: nvmem sysfs (/sys/bus/nvmem/devices/sunxi-sid0/nvmem)
SID offset 0x48 = 0x00000018  (original code 0x01, replacement code 0x00)
Code used: 0x01 (original code, bits [11:4]; the replacement code wins when it is not zero)
SID offset 0x00, low 16 bits (market id) = 0xff10

--- CPU ---
Your chip grade: CPU speed0 (Allwinner table vf0100)
Allwinner-approved maximum: little cores 0-3 up to 1416 MHz, big cores 4-7 up to 1800 MHz
  (Armbian sun55i-a523-cpu-opp.dtsi, from Allwinner vf table V0.71)
Kernel says: Using CPU speed bin speed0
This kernel, policy0 (cores 0 1 2 3): hardware max 1416 MHz; current limit 1416 MHz; now 936 MHz (governor ondemand)
  This kernel's hardware max matches the approved 1416 MHz.
This kernel, policy4 (cores 4 5 6 7): hardware max 1800 MHz; current limit 1800 MHz; now 1008 MHz (governor ondemand)
  This kernel's hardware max matches the approved 1800 MHz.

--- GPU (Mali-G57) ---
GPU voltage (vdd-gpu-sys): 920 mV
Your chip grade: GPU bin 1
Allwinner-approved maximum: 696 MHz (vendor GPU table vf1920, at 920 mV)
  Every chip is approved for 150/200/300/400/600 MHz; higher speeds depend on the grade.
This kernel currently allows up to 696 MHz (available_frequencies: 150 200 300 400 600 696 MHz)
GPU speed right now: 150 MHz
This kernel's limit matches the approved 696 MHz.

--- Temperatures ---
cpu4-thermal   61.8 C
cpu0-thermal   61.5 C
gpu-thermal    60.0 C
npu-thermal    59.7 C
ddr-thermal    62.1 C

WARNING: running the CPU or GPU faster than the approved maximum for your
chip grade is overclocking. It can cause crashes, hangs, overheating or
a shorter chip life. Two chips of the same grade can still behave differently.
```

The "now" speeds and temperatures change from moment to moment. On this boot the GPU devfreq already
listed 696 MHz because of the separate 696 MHz GPU test running that afternoon. The patched GPU kernel
normally lists 150-600 MHz.

## How to read the result

- **Your chip grade: CPU speedN** is the grade Armbian's CPU driver picked. `dmesg` shows the same thing as
  `sun50i_cpufreq_nvmem: Using CPU speed bin speedN`.
- **Allwinner-approved maximum** is the highest speed in Allwinner's table for that grade.
- **This kernel** shows what the running kernel actually allows right now. It can be lower than the approved
  maximum, for example when a feature is not enabled yet. That is not a fault.
- **GPU bin** is Allwinner's GPU grade. The GPU table also depends on the GPU voltage, which is fixed at
  920 mV on the Avaota-A1.

## The tables

### CPU grade decode

Source: Armbian sunxi-7.4 kernel, `drivers/cpufreq/sun50i-cpufreq-nvmem.c`, function
`sun55i_a523_efuse_xlate()`. It follows Allwinner's BSP driver
`bsp/drivers/cpufreq/sun50i-cpufreq-nvmem.c` (`sun55iw3_nvmem_xlate`) in AvaotaSBC/linux.

| Code from SID 0x48 | Allwinner table | Armbian CPU grade |
| --- | --- | --- |
| 0x00 (unprogrammed) | vf0100 or vf0201, chosen from other fuses | speed0 |
| 0x01 | vf0100 | speed0 |
| 0x02 | vf0200 | speed0 |
| 0x12 | vf0201 | speed0 |
| 0x21 | vf0102 | speed1 |
| 0x04 | vf0300 | speed2 |
| 0x14 | vf0301 | speed2 |
| 0x24 | vf0302 | speed3 |
| 0x05 | vf0400 | speed4 |
| 0x06 | vf0500 | speed5 |
| 0x26 | vf0502 | speed6 |
| anything else | unknown | Armbian uses speed0 and logs a warning; the script prints "unknown" |

### CPU maximum speed per grade

Source: Armbian sunxi-7.4, `arch/arm64/boot/dts/allwinner/sun55i-a523-cpu-opp.dtsi` (from Allwinner vf table V0.71).

| CPU grade | Little cores 0-3 max | Big cores 4-7 max |
| --- | --- | --- |
| speed0 | 1416 MHz | 1800 MHz |
| speed1 | 1008 MHz | 1800 MHz |
| speed2 | 1416 MHz | 1800 MHz |
| speed3 | 1008 MHz | 1800 MHz |
| speed4 | 1416 MHz | 1800 MHz |
| speed5 | 1416 MHz | 1584 MHz |
| speed6 | 1008 MHz | 1584 MHz |

1992 MHz exists in Allwinner's tables only for vf0400 (speed4) and needs 1.22 V, above this board's
1.16 V limit, so Armbian leaves it out.

### GPU grade decode

Source: AvaotaSBC/linux branch linux-6.6, `bsp/drivers/gpu/panfrost/panfrost_devfreq.c`
(`sunxi_get_gpu_opp_table_name`) and `arch/arm64/boot/dts/allwinner/sun55iw3p1.dtsi` (`gpu_vf_mapping_table`).

| Code from SID 0x48 | GPU bin |
| --- | --- |
| 0x00, and market id (SID 0x00, low 16 bits) = 0x5200 | 0 |
| 0x01 | 1 |
| 0x02 | 2 |
| 0x12 | 21 |
| 0x04 | 3 |
| 0x14 | 31 |
| 0x05 | 4 |
| 0x06 | 5 |
| any other code (including 0x00 with another market id, 0x21, 0x24, 0x26) | 1 (the driver starts at bin 1 and keeps it when the code is not in the table) |

The driver then names the table `vf<bin><voltage in mV>`, for example `vf1920` for bin 1 at 920 mV.

### GPU maximum speed per bin

Source: AvaotaSBC/linux branch linux-6.6, `arch/arm64/boot/dts/allwinner/sun55iw3p1.dtsi`, `gpu_opp_table`.
150, 200, 300, 400 and 600 MHz are listed for every chip (150-300 are commented out in that file but are
the same universal speeds). Higher speeds depend on the bin and the GPU voltage:

| GPU speed | Allowed for (920 mV) | Allowed for (900 mV) |
| --- | --- | --- |
| 648 MHz | none | bin 0 (vf0900) |
| 696 MHz | bins 1, 2, 3, 5, 21, 31 | none |
| 744 MHz | bin 4 | none |
| 792 MHz | none (commented out: "only for performance test") | none |

So at the Avaota-A1's fixed 920 mV:

| GPU bin | Approved GPU maximum |
| --- | --- |
| 0 | 600 MHz |
| 1, 2, 3, 5, 21, 31 | 696 MHz |
| 4 | 744 MHz |

## Warning

Running the CPU or GPU faster than the approved maximum for your grade is overclocking. It can cause
crashes, hangs, overheating or a shorter chip life. The script does not change any speed.
