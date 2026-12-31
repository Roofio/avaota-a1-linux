# GPU frequency scaling on the Avaota-A1: why clock changes hang the Mali-G57

Researched 2026-12-29 on Armbian trixie, kernel 7.3.11-edge-sunxi64, booting from eMMC.
Roadmap item 2b. Nothing here has been posted or sent anywhere.

## Summary

The hang comes from the mainline A523 clock driver (`drivers/clk/sunxi-ng/ccu-sun55i-a523.c`), not from
the GPU voltage or from panfrost. Three problems combine:

1. **Wrong divider model.** The GPU clock register (`GPU_CLK_REG`, CCU + 0x670) is not a normal
   `parent / (M+1)` divider. It is a cycle-masking divider: `GPU_CLK = parent * (16 - M) / 16`
   (T527 user manual v0.92, section 2.7.6.58). Mainline uses the normal divider, so whenever M > 0 the
   GPU runs much faster than Linux reports.
2. **The GPU clock may retune its parents.** `gpu_clk` has `CLK_SET_RATE_PARENT`. `pll-gpu` is only
   protected from rate changes while it is in use (`CLK_SET_RATE_GATE`). Once the GPU moves to another
   parent, the next rate request can reprogram `pll-gpu`. The `pll-periph0-800M` divider can be retuned too.
3. **An unsuitable parent is allowed.** Mainline lists `pll-periph0-800M` as a GPU parent. The vendor
   driver removes it: "If GPU use pll-peri0-800m, gpu will occur job fault".

With the Dec 28 overlay, this left `pll-gpu` at 1200 MHz. Every OPP then ran the GPU at 1050 or
1125 MHz, while Linux reported 400, 600 or 648 MHz.

The fix is a kernel patch to the clock driver. An upstream series exists but is not merged, and
Linux 7.4 does not fix this.

## What happened on Dec 28

The overlay `overlays/avaota-a1-gpufreq.dts.broken` added OPPs of 400, 600 and 648 MHz at 920 mV.
The kernel log of that boot (22:54 EST) shows 121 `gpu sched timeout` messages, plus soft-reset
timeouts, `JOB_BUS_FAULT`, MMU page faults and `AS_ACTIVE bit stuck`. There were no clock warnings.

## Reproduction on this board

I booted the same overlay once more, with a one-shot rollback service. Real GPU frequency was
measured with the Mali cycle counter (`GPU_CYCLE_COUNT`, GPU + 0x90).

Boot sequence, read from the registers and devfreq `trans_stat`:

1. Boot clock: `pll-gpu` = 432 MHz (N=36, P=2), GPU on `pll-gpu` with M=0.
2. panfrost's devfreq init picks the lowest OPP at or above 432 MHz, which is 600 MHz.
   The driver gets 600 MHz by retuning `pll-periph0-800M` down to 600 MHz and switching to it.
   `pll-gpu` is now unused and unprotected.
3. About 56 ms later the GPU is idle, so devfreq drops to 400 MHz. The driver programs `pll-gpu` to
   1200 MHz and sets M=2, believing that gives 1200/3 = 400 MHz. The hardware gives 1200*14/16 = 1050 MHz.

| OPP requested | Linux reports | Register | Real clock (measured) |
|---|---|---|---|
| 400 MHz | 400 MHz | pll-gpu 1200, M=2 | 1050 MHz |
| 600 MHz | 600 MHz | pll-gpu 1200, M=1 | 1126 MHz |
| 648 MHz | 600 MHz (devfreq shows 648) | pll-gpu 1200, M=1 | 1126 MHz |

Under load: 0.94 fps with 6 GPU errors in 3 seconds. So "hangs at any clock, even 400 MHz" is
explained: none of the OPPs actually ran at its labelled speed.

devfreq's userspace `set_freq` does work. The `cur_freq` it reports is the requested OPP, which is
why 648 appeared even though the clock framework had settled on 600.

## Clock tests without devfreq

I used a temporary kernel module (`~/gpudvfs/gpudiag.ko` on the board, not installed) to change the
GPU clock directly. Benchmark: `tools/gpubench.c`, heavy shader, 1920x1080, 4 s.

| Setting | Linux reports | Real clock | fps | GPU errors |
|---|---|---|---|---|
| Boot default, pll-gpu 432, M=0 | 432 | 432 | 10.44 | 0 |
| Request 216 (pll-gpu 432, M=1) | 216 | 405 | 9.75 | 0 |
| Parent pll-periph0-600M, M=0 | 600 | 600 | 14.42 | 0 |
| Parent pll-periph0-400M, M=0 | 400 | 400 | 9.71 | 0 |
| Parent pll-periph0-300M, M=0 | 300 | 300 | 7.28 | 0 |
| Request 400 from 432 (800M, M=1) | 400 | 750 | 18.08 | 0 |
| Then request 600 (pll-gpu retuned to 600) | 600 | 600 | 14.50 | 0 |
| Request 648 while pll-gpu unused (pll-gpu 648) | 648 | 648 | 15.62 | 0 |
| pll-gpu 1200, M=2 (3 s run) | 400 | 1050 | 0.88 | 10 |

Takeaways:

- The masking formula is confirmed on this board: M=1 on 432 gives 405, M=1 on 800 gives 750.
- A correct 600 MHz works and is about 38% faster than the 432 MHz default.
- Changing the clock while the GPU is busy did not cause errors by itself (10 rounds of
  400/600 switching under load, 0 errors). No extra reset or power-domain step is needed.
- 750 MHz from the 800M parent happened to survive a 4 s test here. That is still above the vendor's
  universal 600 MHz limit, so it should not be used.
- When mainline retunes `pll-gpu`, it picks the lowest N with no output divider (600 MHz = N=25, P=1).
  The vendor driver requires N >= 50 and a minimum output of 600 MHz. Avoid retuning `pll-gpu` with the
  current driver.

## The other suspects

**Voltage.** The GPU rail is AXP717 DCDC2, `vdd-gpu-sys`, shared with the system rail. The PMIC can
adjust it (0.5-1.2 V in 10 mV steps), but the device tree pins it at 920 mV, and it reads 920 mV.
The vendor table asks for 900 mV, so 920 mV is enough. The other A523/T527 boards in mainline
(Orange Pi 4A, Cubie A5E, X96Q Pro+) use the same fixed 920 mV. Voltage is not the cause.

**OPP table.** 400 and 600 MHz are valid vendor rates and the CCU can produce both exactly. The
problem is how the driver produces them. 648 MHz is a speed-bin rate: the vendor only allows it on
bin 0 at 900 mV. This chip's efuse (SID offset 0x48 = 0x18) decodes to vendor bin 1, which at 920 mV
allows 696 MHz. Stick to 600 MHz until speed-bin handling exists.

**panfrost.** The A523 uses the generic `arm,mali-valhall-jm` setup. Rate changes are a plain
`dev_pm_opp_set_rate()`. The GPU clock stays on even while the GPU power domain is off. The manual
says the GPU clock mux switch is glitch-free. Nothing in panfrost needs changing for this.

**Linux 7.4 update-bit changes.** The 7.4 Allwinner clock pull
(https://lists.infradead.org/pipermail/linux-arm-kernel/2026-October/1185144.html) only touches MBUS,
IOMMU, DRAM and the timer clocks. `gpu_clk` is identical in 7.3 and 7.4. The vendor driver uses the
update bit (bit 27, `UPD_KEY_VALUE`) only on MBUS, IOMMU and DRAM, not on the GPU clock. 7.3.11
already carries those fixes as stable backports. Upgrading to 7.4 will not fix GPU scaling, and
sunxi/clk-for-7.5 has no GPU clock change either.

## How the vendor BSP does it

From AvaotaSBC/linux 5.15 (the 6.6 branch has the same clock definition):

- `gpu_clk` parents: `pll-gpu`, (empty slot for 800M), 600M, 400M, 300M, 200M. No `CLK_SET_RATE_PARENT`.
- `pll-gpu` uses `CLK_SET_RATE_UNGATE`, N between 50 and 105, output 600-2520 MHz.
- The GPU node has a third clock, `clk_parent` = `pll-gpu`. The driver sets it once at probe to the
  highest allowed OPP and keeps it enabled. Runtime scaling then only moves the mux and divider.
- OPPs: 150/200/300/400/600 MHz for all chips, plus 648/696/744 MHz depending on the efuse bin and
  the rail voltage. Voltage is not changed at runtime; the table is chosen from the current voltage.
- The vendor driver also models the divider as linear, so its lower OPPs are mislabelled too. It
  avoids the worst cases by never using the 800M parent and never retuning `pll-gpu` at runtime.

## Other boards with panfrost devfreq

- **MediaTek MT8192/MT8195 (Mali-G57):** the GPU clock is a dedicated PLL (MT8192) or a clock fed by
  it (MT8195), with a normal OPP table. panfrost only adds suspend handling.
- **Amlogic G12:** two identical clock paths behind a glitch-free mux, so the clock driver can set up
  the idle path and switch over. OPP rates are the exact rates the clock tree produces.
- **Allwinner H616:** Armbian ships a GPU OPP table with the `<target min max>` voltage form.
- **RK3588 (G610):** uses panthor and an SCMI clock, so it is not directly comparable.

In each case the clock driver produces the requested rate correctly. panfrost itself does not do any
special reset on a rate change.

## Upstream status

Juan Manuel López Carrillo's series, tested on an Orange Pi 4A:

- v2, Aug 3, 2026: "[PATCH v2 0/3] clk: sunxi-ng: fix the A523/T527 GPU clock model, enable GPU DVFS"
  https://lore.kernel.org/all/20260803180755.288793-1-juanmanuellopezcarrillo@gmail.com/
  1. New `ccu_maskdiv` clock type for the (16-M)/16 divider.
  2. Switch `gpu_clk` to it, drop `pll-periph0-800M` and drop `CLK_SET_RATE_PARENT`.
  3. Add OPPs 150/200/300/400/600 MHz at `<900000 900000 920000>` to `sun55i-a523.dtsi`.
- v1: https://lore.kernel.org/all/20260719211319.982285-1-juanmanuellopezcarrillo@gmail.com/
- Original discussion with Chen-Yu Tsai:
  https://lore.kernel.org/all/20260719153122.892013-1-juanmanuellopezcarrillo@gmail.com/

There is no v3 and no maintainer reply to v2. Only the automated Sashiko review commented. It is not
in 7.4, 7.5 or linux-next-20261221. Armbian's sunxi-7.3 patches have no A523 GPU clock or OPP change.

## Fix plan

### Proper fix: kernel patch

Build on the v2 series and address the review comments before sending it to Armbian or upstream:

1. Use the masking divider for `gpu_clk`. Fix the rounding in `ccu_maskdiv_set_rate()` by rounding
   to the nearest kept-cycle count, so it programs the same M that `determine_rate()` chose.
2. Remove `pll-periph0-800M` from the parents with a mux table `{0, 2, 3, 4, 5}`. In the CCU probe,
   move the GPU off hardware index 1 if the bootloader left it there.
3. Drop `CLK_SET_RATE_PARENT` from `gpu_clk`.
4. Add the 150-600 MHz OPP table with `opp-microvolt = <900000 900000 920000>`.
5. Optionally connect the existing `gpu-thermal` 90 C passive trip to the GPU cooling device.
   Armbian's thermal zone currently has no cooling map.

A smaller Armbian-only alternative is to model `gpu_clk` as a plain mux with no divider, choosing
between `pll-gpu`, 600M, 400M, 300M and 200M. That gives exact 200/300/400/600 MHz OPPs with a
one-file change, at the cost of losing 150 MHz.

Later: allow 696 MHz for bin 1 by setting `pll-gpu` once at boot with vendor-valid PLL settings
(N >= 50) and reading the speed bin from the SID.

### Stopgap without a kernel build (not verified across a reboot)

A fixed 600 MHz overlay that only changes the parent:

```dts
/dts-v1/;
/plugin/;

&gpu {
	assigned-clocks = <&ccu 51>;		/* CLK_GPU */
	assigned-clock-parents = <&ccu 5>;	/* CLK_PLL_PERIPH0_600M */
};
```

Do not add `assigned-clock-rates`. Once the GPU leaves `pll-gpu`, a rate request would retune
`pll-gpu`. The same parent switch worked when done by hand after boot.

**The reboot test of this overlay did not come back.** The board went offline after the reboot at
about 11:43 EST on Dec 29 and was still unreachable several minutes later. I could not tell whether
the overlay caused this or whether the board hung while shutting down from the broken-overlay boot,
where the GPU had been left at 1050 MHz. A one-shot service (`gputest-oneshot.service`) was set to
restore `/boot/armbianEnv.txt` from `/boot/armbianEnv.txt.bak-gputest` early in boot. If the board
reached that point, the next power cycle boots the normal overlays. If it hung before that, the
test overlay is still listed in `armbianEnv.txt`.

I do not recommend an overlay-only devfreq table on the current driver. Any OPP that leaves `pll-gpu`
lets the driver retune it later.

## Files

- `overlays/avaota-a1-gpufreq.dts.broken`: the Dec 28 overlay.
- `overlays/avaota-a1-gpu600.dts.untested`: the fixed 600 MHz stopgap. Do not enable until the failed
  reboot is understood.
- On the board, `~/gpudvfs/` holds the diagnostic module and scripts. `/boot/overlay-user/avaota-a1-gpu600.dtbo`
  and `/etc/systemd/system/gputest-oneshot.service` were left there.

## Warning: the fixed-600 MHz overlay hangs boot (Dec 29, 2026)

Booting with `avaota-a1-gpu600` hung early in boot, twice in a row, including after a full power cycle (the board got warm). The one-shot rollback service never ran, so the hang happens before systemd starts. Recovery: boot from the microSD card, mount the eMMC boot partition, and remove the overlay from `user_overlays=` in `armbianEnv.txt`. The overlay was renamed `avaota-a1-gpu600.dtbo.hangs-boot` on the board. Setting 600 MHz at runtime (after boot) worked fine, so a working fix needs the kernel clock patch, not a boot-time overlay.



## Kernel patch built and tested (Dec 29, 2026)

The fix plan above is now a working kernel. The patches and drafts are in `upstream/gpu-clk/` (start with
`README.md` there). Nothing has been submitted.

- Juan Manuel López Carrillo's v2 series was rebased onto 7.4. His authorship is kept.
- Added: nearest-step rounding in `ccu_maskdiv_set_rate()`, respect for `CLK_SET_RATE_NO_REPARENT`, and a
  probe-time move off mux index 1 if firmware left the GPU there.
- Added for Armbian: the 90 °C `gpu-thermal` trip now throttles the GPU. The 60 °C trip is left unused because
  the idle board already sits near 60 °C.
- Supply checked: `vdd-gpu-sys` (AXP717 DCDC2) is fixed at 920 mV, inside the OPP range of 900-920 mV.

| GPU speed asked | Source used | Register | Measured | fps |
|---|---|---|---|---|
| 150 MHz | pll-periph0-200M, M=4 | 0x85000004 | 150.0 MHz | 3.66 |
| 200 MHz | pll-periph0-200M, M=0 | 0x85000000 | 200.0 MHz | 4.87 |
| 300 MHz | pll-periph0-300M, M=0 | 0x84000000 | 300.0 MHz | 7.30 |
| 400 MHz | pll-periph0-400M, M=0 | 0x83000000 | 400.0 MHz | 9.72 |
| 600 MHz | pll-periph0-600M, M=0 | 0x82000000 | 600.1 MHz | 14.54 |

Benchmark: `tools/gpubench.c`, heavy shader, 1920x1080, 4 s. Before the fix the GPU was stuck at 432 MHz and scored 10.44 fps. The earlier hand-set 600 MHz scored 14.42 fps. "Measured" comes from the GPU's own cycle counter.

- **Automatic scaling:** idle drops to 150 MHz, load goes up to 600 MHz (14.45 fps in that run).
- **Switching under load:** 50 speed changes while rendering, 0 GPU errors.
- **10-minute load:** 8,731 frames in 600 s, 14.55 fps average, held 600 MHz, 0 errors. GPU temperature rose from 64.5 °C to about 69.5 °C and levelled off.
- **Thermal limit:** temporarily lowering the 90 °C trip made the GPU throttle from 600 to 200 MHz within 4 s. Restoring 90 °C brought it back to 600 MHz.
- **Boot:** booted twice. The first time the GPU driver was held back until after boot. The second time it loaded normally.
- **dmesg:** no panfrost or clock errors. The GPU voltage stayed at 920 mV and pll-gpu stayed at 432 MHz.
- **Everything else:** CPU scaling, top USB 3.0 (5000M), 5 GHz Wi-Fi, Bluetooth, both Ethernet ports and the LCD still work.

The board now boots `/boot/k74g`. Go back with `sudo sh /boot/kswitch.sh k74p` and reboot.


## 696 MHz test on this board (Dec 29, 2026)

Runtime-only test on k74g for this chip's vendor bin 1. Details are in `upstream/gpu-clk/local-696/`.

- pll-gpu was set to 696 MHz with the vendor-valid N=58, P=2 and held on. The GPU used pll-gpu with M=0.
- Measured 696.0 MHz, 16.83 fps. 80 switches across all OPPs under load had 0 errors.
- 10-minute soak: 16.85 fps, 0 errors, peak 71.8 °C. Switching back to 600 and 150 MHz worked.
- The following step, unloading the test module and retrying without holding pll-gpu on, hung the board.
  The output was lost, so the exact cause is unknown.
- An Avaota-A1-only 696 MHz OPP change is drafted but was not booted. The device tree alone cannot program
  pll-gpu with the vendor-valid settings.
- Future work: 696 MHz stays out of the shared and upstream patches until mainline has GPU speed-bin handling.


## 696 MHz turned on after every boot (Dec 29, 2026)

Local to this board only. The kernel and boot slot are unchanged (k74g). Copies of the files are in
`upstream/gpu-clk/local-696/boot/`.

How it works:
- About 45 seconds after boot, once the network and SSH are up, `gpu696.timer` starts `gpu696.service`.
- The service only runs if `/etc/gpu696.arm` exists. It deletes that file and saves the change to disk first.
- It then loads `/usr/local/lib/gpu696/gpu696.ko` the same way as the passing runtime test: pll-gpu at
  696 MHz (N=58, P=2), held on, with a 696 MHz OPP added to the running system.
- Three minutes later, if there are no GPU errors and the GPU is below 85 °C, `gpu696-rearm` recreates
  `/etc/gpu696.arm` for the next boot.
- If the board hangs while turning 696 MHz on, the file is already gone, so the next power cycle comes up
  with the normal 600 MHz limit.
- If you reboot within those 3 minutes, the next boot also comes up at 600 MHz. Recreate the file to turn it back on.
- Never unload or reload `gpu696` by hand. The earlier hang happened during an unload and reload.

Results:
- First boot: 696 MHz enabled 54 s after boot. Measured 696.2 MHz under load, 16.72 fps, idle 150 MHz, no errors. Re-armed.
- Second boot: enabled 72 s after boot. Measured 695.8 MHz under load, 16.71 fps, idle 150 MHz, no errors. Re-armed.
- 10-minute soak at 696 MHz after the second boot: 10,111 frames, 16.85 fps, 0 errors, peak GPU temperature 74.4 °C.

To turn it off:

```
sudo systemctl disable gpu696.timer
sudo rm -f /etc/gpu696.arm
sudo reboot
```

To turn it back on:

```
sudo systemctl enable gpu696.timer
sudo touch /etc/gpu696.arm
sudo reboot
```

This module is built for the current 7.4.0-edge-sunxi64 kernel. Turn it off before switching to another kernel.


## Grade check before 696 MHz is turned on (Dec 29, 2026)

Every A523/A527 chip has a factory speed grade ("bin") burned in at the factory. At the board's
920 mV GPU voltage, Allwinner approves 696 MHz for GPU bins 1, 2, 3, 5, 21 and 31, and 744 MHz for
bin 4. Bin 0 is only approved for 600 MHz. See `docs/10-check-your-chip-grade.md`.

From now on, `gpu696.service` checks the grade before it does anything else:

- `gpu696.service` has a new line, `ExecCondition=/usr/local/sbin/gpu696-gradecheck`. systemd runs
  that script before `gpu696-enable`.
- The script reads the chip's grade from the efuse (SID offset 0x48), the same way
  `tools/avaota-speedbin.sh` does, and reads the GPU voltage (`vdd-gpu-sys`).
- It allows 696 MHz only for GPU bins 1, 2, 3, 4, 5, 21 and 31, and only if the GPU voltage is at
  least 920 mV. Bin 4 is included because it is approved up to 744 MHz, so 696 MHz is within spec.
- Bin 0, an unknown grade code, a failed efuse read, or a voltage that is missing or below 920 mV
  all mean "not approved". The service is then skipped, `gpu696.ko` is not loaded, and the GPU
  stays at 600 MHz. Unknown codes are refused on purpose, even though Allwinner's own driver treats
  them as bin 1.
- The script writes one line to the system log saying why it passed or refused.
- The arm-flag safety is unchanged. If the grade check refuses, `gpu696-enable` never runs, so
  `/etc/gpu696.arm` is left alone and nothing is loaded.

To see what the check decided on this boot:

```
sudo journalctl -u gpu696.service -b
```

A line starting `gpu696 grade check: PASS` means 696 MHz was allowed. A line containing
`NOT approved` means it stayed at 600 MHz, and the same line says why.

To run the check yourself without changing anything:

```
sudo /usr/local/sbin/gpu696-gradecheck; echo "exit code $?"
```

Exit code 0 means approved, 1 means not approved.

Test options, only for checking the script: `--test-sid FILE` reads a binary copy of the efuse
instead of the real one, and `--test-uv MICROVOLTS` pretends the GPU voltage is that value.

Results on this board (GPU bin 1, 920 mV):
- By hand: PASS, exit 0. Copies of the real efuse: PASS.
- Fake efuse files: all zeros, bin 0 (code 0 with market id 0x5200), code 0 with another market id,
  unknown codes 0x21 and 0x24, a short file, an empty file and a missing file were all refused, exit 1.
- Pretend voltage 900 mV (bin 1 and bin 4) and an unreadable voltage: refused, exit 1.
- Bins 2, 3, 4, 5, 21 and 31 in fake files: PASS. A replacement code of bin 4 over an original bin 1: PASS (bin 4).
- A dummy service with the same `ExecCondition`: a refused check skipped the start command and logged
  the reason; a passing check ran it.
- Reboot at 5:44:59 PM ET. Boot at 5:45:20 PM ET. At 5:46:19 PM ET the log shows
  `gpu696 grade check: PASS: SID 0x48=0x00000018 code=0x01 market=0xff10, GPU bin 1, approved max 696 MHz, GPU voltage 920 mV. 696 MHz allowed.`
  At 5:46:24 PM ET: `696 MHz enabled: 150000000 200000000 300000000 400000000 600000000 696000000`.
- At 5:49:25 PM ET `gpu696-rearm` logged `re-armed for next boot`, and `/etc/gpu696.arm` was back.
  Checked at 5:50:28 PM ET (5 min uptime): 696 MHz still in available_frequencies, 0 GPU errors,
  GPU 59.7 °C, `gpu696` loaded, both Ethernet ports at 1000, kernel packages still on hold.

Files: `/usr/local/sbin/gpu696-gradecheck` and `/etc/systemd/system/gpu696.service` on the board.
Copies are in `upstream/gpu-clk/local-696/boot/`. The old service file is saved as
`gpu696.service.bak-gradegate`.
