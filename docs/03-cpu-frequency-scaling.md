# Turn on CPU frequency scaling (Avaota-A1, Armbian edge)

Out of the box, Armbian's Avaota-A1 image leaves all 8 cores stuck at **768 MHz**, the safe speed U-Boot sets at boot.
Armbian's edge kernel already contains everything needed for frequency scaling (CPU clock driver, speed-bin reader,
speed/voltage tables, dual-phase regulator fix), but only the Radxa Cubie A5E's device tree switches it on.
A small device tree overlay switches it on for the Avaota-A1. No kernel compile needed.

Verified 2026-12-28 on Armbian 27.2.0-trunk.2 (trixie), kernel `7.3.11-edge-sunxi64`.

## Result

| | Before (fixed 768 MHz) | After (scaling on) |
| --- | --- | --- |
| Little cores 0-3 | 768 MHz | 408-1416 MHz |
| Big cores 4-7 | 768 MHz | 408-1800 MHz |
| `sysbench cpu`, 1 thread | 385.75 events/s | 710.35 events/s (1.84x) |
| `sysbench cpu`, 8 threads | 2796.89 events/s | 5967.74 events/s (2.13x) |
| Temperature, 30 s all-core load | ~47-49 °C | ~47 °C idle, 65 °C peak, back under 50 °C ~20 s later |

Board used: speed bin `speed0` (from `dmesg`). No heatsink, open air.

## Check first: does your kernel have the support?

```
grep -E "CPUFREQ_DT=|SUN50I_CPUFREQ_NVMEM" /boot/config-$(uname -r)
ls /boot/dtb/allwinner/ | grep cubie-a5e
```

You want `CONFIG_CPUFREQ_DT=y`, `CONFIG_ARM_ALLWINNER_SUN50I_CPUFREQ_NVMEM=y`, and a `sun55i-a527-cubie-a5e.dtb`.
If they are missing, update first: `sudo apt update && sudo apt full-upgrade`, then reboot.

## Install the overlay

1. Copy `overlays/avaota-a1-cpufreq.dts` from this repo/folder to the board (for example into `~/cpufreq/`).
   It holds the speed/voltage tables (copied from Armbian's `sun55i-a523-cpu-opp.dtsi`) and points each cluster at its
   power rail: AXP717 DCDC1 (`reg_dcdc1`, "vdd-cpul") for cores 0-3, and AXP323 DCDC1+DCDC2 in dual-phase
   (`reg_dcdc1_323`, "vdd-cpub") for cores 4-7.
2. Back up the boot settings, then install it:

   ```
   sudo cp /boot/armbianEnv.txt /boot/armbianEnv.txt.bak-precpufreq
   sudo armbian-add-overlay ~/cpufreq/avaota-a1-cpufreq.dts
   sudo reboot
   ```

   `armbian-add-overlay` compiles it into `/boot/overlay-user/avaota-a1-cpufreq.dtbo` and adds
   `user_overlays=avaota-a1-cpufreq` to `/boot/armbianEnv.txt`. Overlays survive kernel updates.

Optional dry run before rebooting (needs `sudo apt install device-tree-compiler`):

```
dtc -@ -I dts -O dtb -o /tmp/t.dtbo ~/cpufreq/avaota-a1-cpufreq.dts
fdtoverlay -i /boot/dtb/allwinner/sun55i-t527-avaota-a1.dtb -o /tmp/test.dtb /tmp/t.dtbo && echo MERGE_OK
```

## Check it worked

```
for p in /sys/devices/system/cpu/cpufreq/policy*; do echo $p; cat $p/related_cpus $p/scaling_available_frequencies; done
sudo dmesg | grep -iE "cpufreq|speed bin"
```

Expected: `policy0` (cores 0 1 2 3) up to `1416000`, `policy4` (cores 4 5 6 7) up to `1800000`,
and `sun50i_cpufreq_nvmem: Using CPU speed bin speedN`. Governor is `ondemand`.

## Temperature limits (already built in)

Both CPU zones (`cpu0-thermal`, `cpu4-thermal`) are linked to the CPU clusters, so the kernel slows them down when hot:

| Trip | Temperature | What happens |
| --- | --- | --- |
| passive | 70 °C | starts throttling |
| passive | 90 °C | throttles harder |
| critical | 110 °C | emergency shutdown |

Watch temperatures under load: `watch -n1 cat /sys/class/thermal/thermal_zone*/temp` (values are in milli-°C).
For long full-load jobs, a small heatsink is a good idea.

## Undo / recovery

If the board does not boot after adding the overlay, put the microSD card in a PC. The boot partition is FAT32,
so any OS can open it. Restore `armbianEnv.txt.bak-precpufreq` over `armbianEnv.txt`, or delete the line
`user_overlays=avaota-a1-cpufreq`. To remove it from a working system,
edit `/boot/armbianEnv.txt`, delete that line, and reboot.

## Notes

- 1992 MHz exists in the vendor tables only for one rare speed bin and needs 1.22 V, above this board's 1.16 V limit,
  so 1.8 GHz is the real maximum here.
- Upstream status (Dec 2026): Andre Przywara's "[PATCH v3 0/4] arm64: allwinner: a523: Enable CPU clocks" is not merged yet;
  Armbian carries it plus community OPP/speed-bin patches (armbian/build commit 4d50729b26). The right long-term fix is a small
  patch adding the same two `cpu-supply` lines and the OPP include to `sun55i-t527-avaota-a1.dts` in Armbian.

## Built into the kernel, with thermal safety limits (Dec 29, 2026)

The same change is now written as Armbian patch 1113 in `upstream\armbian-cpufreq\`. It also adds two
safety limits, copied from the Radxa Cubie A5E:

- At **95 °C**, both groups of cores are forced down to at most 1008 MHz (little) and 1344 MHz (big).
- At **100 °C**, they are forced down to at most 1008 MHz (little) and 840 MHz (big).

The kernel can slow them further if needed. These limits apply even if the normal 90 °C throttling is too gentle.

Tested on `7.4.0-edge-sunxi64` with the patched device tree and without the cpufreq overlay:

- Scaling works: 408-1416 MHz and 408-1800 MHz, top speed under load, 408 MHz idle.
- Both CPU thermal zones list the new 95 °C and 100 °C trips.
- Forcing each trip on by temporarily lowering it slowed both clusters, and restoring it released them.

To see the trips:

```
for z in /sys/class/thermal/thermal_zone*; do echo "$(cat $z/type): $(cat $z/trip_point_*_temp | tr '\n' ' ')"; done
```
