# Avaota-A1 roadmap

What we plan to work on next for the Yuzuki Avaota-A1 (Allwinner A527/T527) on mainline Armbian.
Last updated: 2026-12-31. Current setup: Armbian trixie, kernel 7.4.0-edge-sunxi64, booting from eMMC (7.3.11 kept as fallback, see `09-upgrade-to-7.4.md`).

Suggested order: Ethernet and HDMI first (quick), then the eMMC guide, then the fixes below in order.

## Fixes (kernel and driver work)

1. **Top port at USB 2.0 only.** DONE 2026-12-29 with a device tree overlay plus a small driver module
   (no kernel rebuild): see `07-usb-top-port.md`. The top port works at USB 2.0 (480M, 23.1 MB/s read) and also at
   USB 3.0 (5000M, 41.0 MB/s read), with no interrupt storm.
   - Cause of the storm and the missing detection: the `sun4i-usb` driver misprograms the third USB 2.0 PHY.
     The `a523-u2phy` module applies the vendor driver's settings instead.
   - Follow-up: test more devices and hot-plugging.
   - **Kernel patch: BUILT AND TESTED on 7.4 (2026-12-29).** Draft patches are in `upstream/usb-phy/`:
     one fixes `drivers/phy/allwinner/phy-sun4i-usb.c` for the A523's third USB 2.0 PHY, and one enables
     the USB3 nodes in the Avaota-A1 DTS. A full 7.4 kernel with them works at 5000M and 480M with no interrupt storm,
     and the board now runs it. Short term: a pull request to armbian/build.
     Mainline: send the findings to Mikhail Kalashnikov for his A523 USB3 series (no v2 yet as of Dec 29, 2026).
     Draft only, nothing is sent without David.
2. **CPU frequency scaling.** DONE 2026-12-28 with a device tree overlay (no kernel build): see
   `03-cpu-frequency-scaling.md`. Follow-ups: longer stress test / heatsink, and send the Avaota DTS change to Armbian.
   - **TODO: get CPU frequency scaling into mainline for the Avaota-A1.** Short term: pull request to
     armbian/build adding the Avaota DTS patch (OPP include + `cpu-supply` on cpu0-7), like the Cubie A5E's patch 1108.
     PR draft ready (Dec 29, 2026) in `upstream\armbian-cpufreq\` (patch, PR text, how-to), now with 95 °C / 100 °C thermal safety limits. Tested on kernel 7.4.0. Not submitted; for sunxi-7.4 (edge).
     Mainline: depends on Andre Przywara's "[PATCH v3 0/4] arm64: allwinner: a523: Enable CPU clocks" (not merged as of
     Dec 2026), plus the A523 OPP/speed-bin and AXP dual-phase patches. Once those land, send the Avaota DTS patch to
     the linux-sunxi / linux-arm-kernel lists, or reply to that series with a Tested-by from this board.
2b. **GPU frequency scaling — overlay tried and REVERTED (Dec 28, 2026); kernel patch works (Dec 29, 2026).** Mali-G57 is fixed at 432 MHz (bus 200 MHz) on mainline.
   An overlay adding BSP OPPs (400/600/648 MHz at 920 mV) made devfreq appear, but every GPU job then hung
   (`panfrost ... gpu sched timeout`, ~2 per frame), so rendering dropped to ~1 fps at any clock, even 400 MHz.
   Overlay removed; GPU back to normal. Baseline at 432 MHz (`tools/gpubench.c`, offscreen 1920x1080):
   heavy shader 10.47 fps, light shader 88.74 fps, 0 timeouts. Cause found (Dec 29, 2026): the mainline A523 clock driver
   misprograms the GPU clock. Its divider really outputs parent*(16-M)/16, not parent/(M+1), and the driver can
   retune pll-gpu, so that overlay ran the GPU at 1050-1125 MHz while reporting 400-648 MHz. Voltage (fixed 920 mV)
   and panfrost are fine. A correctly set 600 MHz ran cleanly at 14.42 fps (heavy shader). Fix needs a kernel patch
   (upstream v2 series from Aug 2026, not merged; Linux 7.4 does not fix it). See `research-gpu-dvfs.md`.
   - **Kernel patch: BUILT AND TESTED on 7.4 (2026-12-29).** Draft patches are in `upstream/gpu-clk/`, based on
     Juan Manuel López Carrillo's v2 series with the rounding bug fixed. The GPU now scales from 150 to 600 MHz
     (14.54 fps at 600 MHz, 10-minute load with no errors) and throttles above 90 °C. The board runs it from
     `/boot/k74g`. Draft Armbian PR and mailing-list reply are ready; nothing is sent without David.
2c. **microSD UHS speed — NOT FIXABLE in software (checked Dec 28, 2026).** Slot runs 3.3V "SD high-speed"
   4-bit 50 MHz (~20 MB/s) though the card supports UHS-I U1/V10/A1. The SD card power (vmmc) and the PF pin
   bank (vcc-pf) share one fixed 3.3V rail (AXP CLDO3 "vcc-io-mmc-spi-ana"), so the data lines cannot drop to 1.8V
   without also cutting card power. Yuzuki's own BSP DTS (AvaotaSBC/linux linux-6.6) agrees: sdc0 has
   `sunxi-dis-signal-vol-sw`, `max-frequency = 50 MHz` and a comment that the slot has no 1.8V signalling rail.
   Forcing UHS could make the SD card (the boot drive) fail, so it was not tried. Use eMMC for speed.
2d. **Wi-Fi/Bluetooth coexistence on 2.4 GHz (aic8800).** A connected BT speaker kills 2.4 GHz Wi-Fi; the driver
   resets when BT disconnects. Workaround: 5 GHz Wi-Fi (verified Dec 29, 2026). Bluetooth scanning alone also degrades 2.4 GHz (10% loss). A2DP-only audio on 7.4 also drops 2.4 GHz (95% loss), so HFP is not the cause. Draft bug report: `draft-bt-coex-bug-report.md` (not filed). See `research-bt-coex.md`.
2e. **NPU / PPU `sync_state` — INVESTIGATED AND FIXED on 7.4 (Dec 31, 2026).** Pine64's Avaota-A1 ships with an Allwinner A527 (SID market ID `0xff10`, `M00X0000`), which has the NPU fused off in silicon (only T527 `0x5f10` SKUs have the 2 TOPS VIP9000 NPU). Verified live by building and loading `etnaviv.ko` on `7.4.0-edge-sunxi64` (`model: GC0, revision: 0` with power, clocks, and reset active). Disabling `&npu` in `sun55i-t527-avaota-a1.dtb` resolves `sun20i-ppu 7001400.power-controller: sync_state() pending due to 7122000.npu`, brings `state_synced` to `1` (`NPU off-0`), and `overlays=npu` (`sun55i-t527-npu.dtbo`) cleanly re-enables `&npu` for T527 variants. Patch and Armbian PR draft are in `upstream/armbian-npu/` (held, not submitted).
3. **USB 3.0 on the top USB-A port.** Build a kernel with Mikhail Kalashnikov's draft series
   "[PATCH 0/7] arm64: allwinner: a523: add USB3.0 support" (Aug 16, 2025, based on 6.17-rc1), test it,
   and reply on the list with a `Tested-by`. Thread:
   https://lore.kernel.org/linux-arm-kernel/20250816144936.3f2738cc@minigeek.lan/T/
   - Known issue: interrupt storm ("nobody cared") on connect; author promised a fix in v2 (Sept 19, 2026).
   - Plan: Armbian `./compile.sh kernel BOARD=avaota-a1 BRANCH=edge` with the patches in `userpatches`,
     built in WSL on F:, installed on the board with `sudo dpkg -i`. Back up the SD card first.
4. **Vulkan on the Mali-G57 (Mesa "v9" Valhall).** Mesa 27.0.0 PanVK says "Mali-G57 not supported".
   Port the Android-only community PanVK v9 work to the Linux panfrost path:
   - https://github.com/zenithblue-oss/panvk-kbase-android (RC3 claims v9 support)
   - https://github.com/JimVulkan/mali-panvk
   - https://github.com/Noysz/panvk-g99-jm
   Long-term project, probably its own bot.

## Hardware still untested

5. Both Ethernet ports (`end0`, `end1`). DONE Dec 29, 2026: `end1` (corner port) works at 1 Gbps. `end0` (next to HDMI)
   works at 100 Mbps only on this unit, most likely a hardware fault on its gigabit-only wire pairs, not a mainline driver bug.
   See `06-ethernet.md`. Multimeter: jack coils/joints fine (0.7 ohm all pairs), so likely trace or PHY. FLAGGED for other owners to check (help-wanted section + draft forum post in 06-ethernet.md, not posted). Decision: use end1. It linked at 1 Gbps briefly at 12:33 PM, but was back at 100 Mbps after the 7.4 reboot.
6. HDMI and DisplayPort output, then a GPU benchmark (glmark2).
7. Installing to and booting from the eMMC. Read-only check, speed test and factory Android backup DONE (see docs/04-emmc.md); installed and booting from eMMC (Dec 29, 2026). DONE.
8. Bluetooth, onboard SPI LCD, audio jack, IR receiver, CAN, RGB LEDs, buttons.
   Bluetooth DONE (see `05-bluetooth-audio.md`). Onboard SPI LCD works: shows the tty1 login console (photo, Dec 29, 2026).
9. Camera connector `FPC2` (30-pin, 4-lane MIPI CSI) and display connector `FPC1`
   (50-pin, 24-bit parallel RGB + capacitive touch), once we have parts.

## Docs and community

10. eMMC install guide and a troubleshooting page.
11. Pine64 bug report:
    - The 40-pin diagram leaves UART0-TX off pin 8 (it is PB9, mislabeled GPIOE11).
    - The board description says "PCI-e", but no PCIe slot is broken out; the USB3/PCIe link goes only
      to the top USB-A port (per the v1.5 schematic).
12. Hardware status page for the community, built from the "Verified on this board" table in
    `01-getting-started.md`.
13. Chip speed grade check: read-only script `tools/avaota-speedbin.sh` that shows the factory CPU/GPU
    speed grade and Allwinner's approved maximum speeds. DONE Dec 29, 2026. See `10-check-your-chip-grade.md`.
