# Avaota-A1 CPU frequency scaling (DVFS): research findings

Research date: 2026-12-28 (America/New_York). Read-only research; nothing was built or changed on the board.
Board: Yuzuki Avaota-A1, Allwinner T527 (A523 family, sun55iw3), Armbian trixie, kernel 7.3.11-edge-sunxi64.

## 1. Status in brief

- **Mainline does not support CPU frequency scaling on the A523 family yet.** Neither torvalds/linux master
  (7.4.0-rc, Makefile VERSION 7 PATCHLEVEL 4) nor linux-next (snapshot "Add linux-next specific files for 20261221")
  contains the A523 CPU clock driver (\`drivers/clk/sunxi-ng/ccu-sun55i-a523-cpu.c\` returns 404 on master),
  CPU clocks on the CPU nodes, OPP tables, or A523 entries in \`sun50i-cpufreq-nvmem\`.
- **The missing clock driver exists as a posted series:** Andre Przywara, "[PATCH v3 0/4] arm64: allwinner: a523:
  Enable CPU clocks", 2026-09-25. Not merged. The last reply in the thread is a DT-binding review comment from
  Krzysztof Kozlowski on 2026-10-06. No v4 was found.
- **Armbian already carries almost everything.** Commit 4d50729b26 (serg987, 2026-11-15) added the CPU clock
  backport, A523 speed-bin support, OPP tables from the vendor BSP, and the AXP323 dual-phase regulator support
  to sunxi-6.18 and sunxi-7.3. **But only the Radxa Cubie A5E device tree switches it on.** The Avaota-A1 device
  tree does not include the OPP tables and has no \`cpu-supply\`, which is why the board stays at 768 MHz.
- **So the practical fix for David is one small device-tree patch for the Avaota-A1**, modelled on Armbian's
  Cubie A5E patch \`1108-arm64-dts-sun55i-a527-cubie-a5e-enable-cpu-frequency-scaling.patch\`, on top of an
  Armbian edge kernel that already includes the rest. No kernel driver needs to be written.

## 2. What mainline is missing, piece by piece

Checked in torvalds/linux master raw files on 2026-12-28:
- dtsi: https://raw.githubusercontent.com/torvalds/linux/master/arch/arm64/boot/dts/allwinner/sun55i-a523.dtsi
- board dts: https://raw.githubusercontent.com/torvalds/linux/master/arch/arm64/boot/dts/allwinner/sun55i-t527-avaota-a1.dts
- CCU driver: https://raw.githubusercontent.com/torvalds/linux/master/drivers/clk/sunxi-ng/ccu-sun55i-a523.c
- cpufreq nvmem driver: https://github.com/torvalds/linux/blob/master/drivers/cpufreq/sun50i-cpufreq-nvmem.c

| Piece | Mainline master / linux-next | Armbian sunxi-7.3 (build repo main, 2026-12-28) |
|---|---|---|
| CPU clock controller (CPU CCU) driver | **Missing.** Main CCU driver has no CPU PLL clocks; the r-ccu has none either. | **Present**: backport of Przywara v3 (\`drv-clk-sunxi-ng-add-a523-cpu-ccu.patch\`, \`dt-bindings-clock-sun55i-a523-ccu-add-cpu-ccu.patch\`, \`drv-clk-sunxi-ng-add-update-bits-field.patch\`) |
| CPU clock on each CPU node + \`cpu_ccu\` node | **Missing.** CPU nodes only have \`enable-method = "psci"\`. | **Present**: \`arm64-dts-sun55i-a523-add-cpu-clocks.patch\` adds \`clocks = <&cpu_ccu CLK_CPU_L/B>\` and \`cpu_ccu: clock-controller@8817000\` |
| CPU OPP tables | **Missing.** | **Present** but only used by boards that include it: \`arm64-dts-sun55i-a523-add-cpu-opp-tables.patch\` creates \`sun55i-a523-cpu-opp.dtsi\` and the SID cell \`cpu-speed-grade@48\` |
| Speed-bin (efuse) decoding | **Missing.** \`sun50i-cpufreq-nvmem\` matches only sun50i-h6, a100, a133, h616, h618, h700. | **Present**: \`drv-cpufreq-sun50i-add-a523-support.patch\` adds \`allwinner,sun55i-a523/a527/t527\` and \`allwinner,sun55i-a523-operating-points\` |
| cpufreq-dt-platdev blocklist | **Missing** (A523 not listed). | **Present**: \`drv-cpufreq-dt-platdev-blocklist-allwinner-a523-family.patch\` |
| AXP323 dual-phase (poly-phase) programming | **Missing.** Mainline only detects existing poly-phase slaves; no \`x-powers,polyphased\` support. | **Present**: poly-phase RFC backports + \`arm64-dts-sun55i-a523-mark-dual-phased-regulators.patch\` (marks Avaota-A1 AXP323 DCDC1/DCDC2) |
| AXP323 DCDC ramp delay | Present in 7.3.10+ (Armbian dropped its own patch: commit acc63a31de, "upstream 7.3.10 covers it"). AXP323 uses the AXP313A descriptors with ramp_delay 400. | Same |
| \`cpu-supply\` on the Avaota-A1 | **Missing** (no \`cpu-supply\` anywhere in the Avaota dts). | **Missing for Avaota-A1.** Only Cubie A5E has \`1108-...cubie-a5e-enable-cpu-frequency-scaling.patch\`. |
| Thermal zones + CPU cooling | Not in mainline dtsi. | **Present**: \`0903\`/\`0904\` (Mikhail Kalashnikov), CPU zones with 90 °C passive trip bound to the CPUs, \`#cooling-cells = <2>\` on each CPU |

Kernel config: Armbian's \`linux-sunxi-edge.config\` has \`CONFIG_CPUFREQ_DT=m\` and
\`CONFIG_ARM_ALLWINNER_SUN50I_CPUFREQ_NVMEM=m\`, plus \`CONFIG_CPU_THERMAL=y\` and \`CONFIG_SUN8I_THERMAL=m\`.
Source: https://raw.githubusercontent.com/armbian/build/main/config/kernel/linux-sunxi-edge.config

### Can the CPU clocks change rate safely?
Yes, with the new driver. From the v3 driver as carried by Armbian
(\`drv-clk-sunxi-ng-add-a523-cpu-ccu.patch\`):
- The A523 has a separate CPU CCU with PLL1 (little cluster, cores 0-3), PLL3 (big cluster, cores 4-7),
  PLL2 (DSU) and an undocumented "backup" PLL0.
- Each cluster and the DSU has a mux. While a PLL is reprogrammed, a **mux notifier** switches the consumer to
  \`pll-periph0-600m\` ("as recommended by manual") and back, so the cores are never clocked by an unlocked PLL.
- \`sun55i_a523_start_pll()\` refuses to touch a PLL that U-Boot left running with non-1 dividers
  (returns \`-EEXIST\`), because clearing them would make the frequency jump "by at least a factor of 2,
  probably crashing the system". Comment: "For now just be a diva: U-Boot does the right thing already."
- The automated reviewer sashiko-bot flagged a possible race (notifiers registered after the clock provider is
  published) on v3 patch 3/4; Przywara's cover letter says he treated it as a pathological corner case.

### CPU power rails on the Avaota-A1 (schematic v1.5)
Source: https://github.com/AvaotaSBC/Avaota-A1/blob/master/hardware/v1.5/SCH_Avaota%20A1_PINE64_2024-07-02.pdf
(page 3, power). Read from the rendered page:
- **AXP717 DCDC1 → VDD-CPUL** (little cluster, cores 0-3). Mainline dts names it \`vdd-cpul\`, range 900-1160 mV,
  comment: \`Supplies the "little" cluster (1.4 GHz cores)\`.
- **AXP323 (0x36) DCDC1 + DCDC2 → VDD-CPUB** (big cluster, cores 4-7). Both outputs are labelled
  \`VDD-CPUBFB\`, i.e. dual-phase. Mainline dts names it \`vdd-cpub\`, range 900-1160 mV, comment
  \`Supplies the "big" cluster (1.8 GHz cores)\` and \`DCDC2 is polyphased with DCDC1\`.
- **DSU: shares the little-cluster rail.** The BSP Avaota-A1 dts sets \`&dsufreq { dsu-supply = <&reg_dcdc1>; }\`
  and \`&cpu0 { cpu-supply = <&reg_dcdc1>; }\`, where \`reg_dcdc1\` is AXP2202 DCDC1 (AXP2202 is the BSP name for
  the AXP717). Source: https://github.com/AvaotaSBC/linux/blob/linux-5.15/arch/arm64/boot/dts/allwinner/sun55i-t527-avaota-a1.dts
  Armbian's OPP file says the same: "The DSU (cluster L3/interconnect) shares the little-cluster rail".
- AXP717 DCDC2 → VDD-SYS / VDD-GPU etc. (\`vdd-gpu-sys\`, fixed 920 mV). Not a CPU rail.
- AXP717 CPUSLDO → VDD-CPUS (management core). AXP323 DCDC3 → VDD-DNR.

### Speed bin / efuse
- The A523 family stores a DVFS code in the SID at offset **0x48**. Bits [19:12] are a replacement code that
  takes precedence over bits [11:4] when non-zero. Source: Armbian \`drv-cpufreq-sun50i-add-a523-support.patch\`,
  which follows the BSP \`sun55iw3_nvmem_xlate\`.
- BSP source confirms offset 0x48 and shows that an unprogrammed code (0) is resolved from other fuses to
  vf0100 or vf0201: https://github.com/AvaotaSBC/linux/blob/linux-5.15/bsp/drivers/cpufreq/sun50i-cpufreq-nvmem.c
- So yes, a \`sun50i-cpufreq-nvmem\` compatible is needed: \`allwinner,sun55i-a523-operating-points\`.
  The generic \`cpufreq-dt\` path must be blocked for this family so the nvmem driver can pick the bin first.

## 3. Real maximum clocks per cluster (BSP OPP tables)

Source: Avaota BSP kernel, \`sun55i-t527.dtsi\`, vf table version "V0.71":
https://github.com/AvaotaSBC/linux/blob/linux-5.15/arch/arm64/boot/dts/allwinner/sun55i-t527.dtsi

- **Little cluster (cluster0, cores 0-3): up to 1416 MHz** (1.10-1.15 V depending on bin).
  Some bins top out lower: vf0102 and vf0302 and vf0502 stop at 936-1008 MHz.
- **Big cluster (cluster1, cores 4-7): up to 1800 MHz** at 1.15 V for most bins.
  vf0500 and vf0502 stop at 1584 MHz. **1992 MHz exists only for vf0400 and needs 1.22 V.**
- Marketing: Pine64 wiki says "Octa-Core ARM Cortex-A55 ... @2.0GHz" (https://wiki.pine64.org/wiki/Yuzuki_Avaota-A1).
  Avaota docs say "Highlight 2.0GHz" but also "Highest found for 1.8GHz"
  (http://docs.avaota.fun/en-US/avaota-sbc/avaota-a1/hardware/hardware_info).
  The BSP tables support 1.8 GHz as the normal big-cluster maximum; ~2.0 GHz (1992 MHz) is a single-bin OPP at 1.22 V,
  above the 1.16 V regulator-max in the mainline Avaota dts, and Armbian leaves it out on purpose.

### Armbian OPP tables (from the same BSP V0.71), voltages in mV
Little cluster (\`opp-table-cpu-l\`):

| MHz | speed0 | speed1 | speed2 | speed3 | speed4 | speed5 | speed6 |
|---|---|---|---|---|---|---|---|
| 408-936 | 920 | 920 | 900 | 900 | 900 | 900 | 900 |
| 1008 | 960 | 960 | 920 | 920 | - | 920 | 920 |
| 1032 | - | - | - | - | 920 | - | - |
| 1104 | 1000 | - | 960 | - | - | 960 | - |
| 1128 | - | - | - | - | 960 | - | - |
| 1224 | 1050 | - | 1000 | - | 1000 | 1000 | - |
| 1320 | 1120 | - | 1050 | - | 1050 | 1050 | - |
| 1416 | 1150 | - | 1100 | - | 1100 | 1100 | - |

Big cluster (\`opp-table-cpu-b\`): 408/672/840/1008 MHz at 900 mV; 1200 at 920; 1344 at 960; 1488 at 1000;
1584 at 1050 (all bins); 1680 at 1100 and 1800 at 1150 only for speed0-4.

Bin mapping used by Armbian: speed0 = vf0100/0200/0201/unprogrammed; speed1 = vf0102; speed2 = vf0300/0301;
speed3 = vf0302; speed4 = vf0400; speed5 = vf0500; speed6 = vf0502.

Note: the little-cluster floor is 920 mV for speed0/speed1 because the DSU shares that rail and the BSP DSU table
needs 920 mV at 792 MHz DSU for those bins. Mainline leaves the DSU at its boot rate (768 MHz).

## 4. Posted patch series and their status

| Series | Author | Date | Status |
|---|---|---|---|
| [PATCH 0/5] arm64: allwinner: a523: Enable CPU clocks (v1) | Andre Przywara | 2025-09-03 | Superseded by v2/v3. https://lwn.net/Articles/1036605/ and https://patchwork.ozlabs.org/project/devicetree-bindings/cover/20250903000910.4860-1-andre.przywara@arm.com/ |
| [PATCH v2 0/5] arm64: allwinner: a523: Enable CPU clocks | Andre Przywara | 2026-09-17 (UTC) | Superseded by v3. https://lore.kernel.org/linux-arm-kernel/20260917223913.1855301-1-andre.przywara@arm.com/ |
| [PATCH v3 0/4] arm64: allwinner: a523: Enable CPU clocks | Andre Przywara | 2026-09-25 (UTC) | **Latest found, not merged.** Reviews: sashiko-bot 2026-09-25 (race note on 3/4); Krzysztof Kozlowski 2026-09-29 and 2026-10-06 on the binding (wants the \`if\` moved into \`allOf\`, header filename to match compatible, indices starting at 0 or 1). No v4 found. https://lore.kernel.org/linux-devicetree/20260925225112.14081-1-andre.przywara@arm.com/ |
| [RFC PATCH 0/5] mfd: axp20x: program poly-phased regulators | Andre Przywara | 2025-09-19 | RFC, not in mainline master or linux-next. Says ignoring dual-phase "leads to an immediate hang as soon as the cluster leaves the safe 792 MHz/900mv OPP", and calls itself "a prerequisite for the upcoming DVFS support for the A523 family". https://lore.kernel.org/linux-sunxi/20250919000020.16969-1-andre.przywara@arm.com/ |
| A523 CPU OPP / speed-bin / cpufreq patches | serg987 (Armbian) | added 2026-11-15 | **Only found inside Armbian's build repo, not on a mailing list.** No lore posting found. https://github.com/armbian/build/commit/4d50729b26bbbf95b3b7743a46d137c4b8b93e31 |
| Thermal sensors for A523 (zones used for throttling) | Mikhail Kalashnikov | v7 listed in Dec 2026 lkml index | Carried by Armbian (\`0903\`, \`0904\`). Link in Armbian patch: https://lore.kernel.org/r/20260913145527.18148-6-iuncuim@gmail.com |

Also: early driver sketch by apritzel (2025-07-18): https://gist.github.com/apritzel/11db4ccd644d4d0bf1d72088a94587c5

Searches that found nothing: no posted series adding A523 **CPU** OPP tables or cpufreq support on lore/lkml
(lkml subject indexes Sept 2025 - Dec 2026 scanned for a523/a527/t527/sun55i). The GPU DVFS series
("[PATCH v2 0/3] clk: sunxi-ng: fix the A523/T527 GPU clock model, enable GPU DVFS", Juan Manuel López Carrillo)
is about the GPU, not the CPUs: https://lore.kernel.org/linux-arm-kernel/20260803180755.288793-4-juanmanuellopezcarrillo@gmail.com/T/

Community trees checked: iuncuim/linux-sunxi branch \`a523\` has no A523 dtsi at that path; apritzel/linux \`a523-v3\`
dtsi has no OPP entries; walnutpi/linux master has no A523 dtsi. None showed CPU clock/OPP support.

### Armbian sunxi-7.3 patches relevant here (all listed in series.conf, none disabled)
Repo: https://github.com/armbian/build/tree/main/patch/kernel/archive/sunxi-7.3
- \`patches.armbian/drv-clk-sunxi-ng-add-update-bits-field.patch\`
- \`patches.armbian/dt-bindings-clock-sun55i-a523-ccu-add-cpu-ccu.patch\`
- \`patches.armbian/drv-clk-sunxi-ng-add-a523-cpu-ccu.patch\`
- \`patches.armbian/arm64-dts-sun55i-a523-add-cpu-clocks.patch\`
- \`patches.armbian/dt-bindings-opp-sun50i-add-a523-operating-points.patch\`
- \`patches.armbian/drv-cpufreq-sun50i-add-a523-support.patch\`
- \`patches.armbian/drv-cpufreq-dt-platdev-blocklist-allwinner-a523-family.patch\`
- \`patches.armbian/arm64-dts-sun55i-a523-add-cpu-opp-tables.patch\`
- \`patches.armbian/arm64-dts-sun55i-a523-mark-dual-phased-regulators.patch\`
- \`patches.armbian/drv-regulator-axp20x-{refactor-axp20x_is_polyphase_slave,allow-programming-dual-phase-regulator-pairs,support-tri-phase-setup}.patch\`, \`dt-bindings-mfd-x-powers-axp152-add-polyphased-property.patch\`
- \`patches.armbian/1108-arm64-dts-sun55i-a527-cubie-a5e-enable-cpu-frequency-scaling.patch\` (Cubie A5E only)
- \`patches.armbian/1109-arm64-dts-sun55i-a527-cubie-a5e-cpu-thermal-backstop.patch\` (Cubie A5E only)

Armbian commit message for 4d50729b26: "Only the Radxa Cubie A5E uses them." Tested on a Cubie A5E (speed0)
with edge 7.3.4 and current 6.18.63: "cold boot, 30-min random-OPP storm with stress-ng, 0 clock mismatches."
It also says: "Without them [poly-phase backports] DCDC1/DCDC2 stay single-phase and the board hangs when the
big cluster goes to 1.1 V."

## 5. Risks

1. **Clock without voltage scaling.** Raising the CPU clock while the rail stays at its boot voltage can hang or
   crash the board. The BSP tables raise voltage with frequency (e.g. big cluster 1.15 V at 1800 MHz). Any hack
   that only changes the PLL is unsafe above the low OPPs.
2. **Big-cluster dual-phase.** If AXP323 DCDC1/DCDC2 are not programmed to dual-phase, the board hangs when the
   big cluster goes to 1.1 V (Armbian commit message) / leaves "the safe 792 MHz/900mv OPP" (Przywara RFC).
   Armbian edge already carries the fix and marks the Avaota-A1 regulators, so a stock Armbian edge build is OK;
   a plain mainline kernel build without those backports is not.
3. **Wrong speed bin = wrong voltage.** If the bin is misread, a too-low voltage at high frequency can be unstable.
   Unknown codes fall back to speed0 in Armbian's driver.
4. **Heat.** With DVFS on, the Cubie A5E (fanless) reached 108 °C under \`stress-ng --cpu 8\` and shut down near the
   110 °C critical trip, because cooling is only tied to the 90 °C trip with step_wise and no floor. Armbian added
   95/100 °C "backstop" trips for the Cubie A5E only. The Avaota-A1 has the same 90 °C passive / 110 °C critical
   zones (Armbian \`0904\`), so the same risk applies. Watch temperatures during all-core stress.
5. **DSU stays at 768 MHz** in this implementation. Probably fine functionally, but memory/L3-heavy workloads may
   not scale fully. Not measured.
6. **U-Boot hack.** Vendor U-Boot sets the core PLL from a \`boot_clock\` value
   (https://github.com/AvaotaSBC/u-boot-sun55i/blob/main/board/sunxi/board.c, \`clock_set_corepll\` in
   \`arch/arm/mach-sunxi/clock_sun55iw3.c\`). It switches the cores to 24 MHz, reprograms the PLL, then switches
   back, and sets the DSU PLL to 936 MHz. Raising \`boot_clock\` would run a fixed higher clock with no voltage
   scaling and no thermal cpufreq cooling, so it is riskier than the DT approach and not recommended.
   Whether Armbian's mainline U-Boot for this board offers the same knob was not checked.

## 6. Recommended plan (beginner-friendly)

Goal: turn on the cpufreq support Armbian already ships, for the Avaota-A1, with one DT patch.

### Step 0. Check what the running kernel already has
On the board:
\`\`\`
uname -r
modinfo sun50i_cpufreq_nvmem | grep -i a523      # shows a523/t527 aliases if Armbian's cpufreq patch is in
ls /lib/modules/$(uname -r)/kernel/drivers/clk/sunxi-ng/ | grep cpu
grep -c cpu_ccu /sys/firmware/devicetree/base/soc/*/compatible 2>/dev/null
ls /proc/device-tree/soc/ | grep 8817000          # cpu_ccu node present?
\`\`\`
Also check the kernel package build date. Armbian added these patches on 2026-11-15, so a 7.3.11 edge kernel
built after that should contain them. If they are missing, a fresh \`./compile.sh kernel BOARD=avaota-a1 BRANCH=edge\`
from current armbian/build will include them.

### Step 1. Back up
Back up the SD card (or use a spare card) and keep the current kernel packages so you can roll back:
\`dpkg -l | grep linux-image\`.

### Step 2. Add one DT patch in userpatches
Armbian applies user patches from \`userpatches/kernel/archive/sunxi-7.3/\` for edge
(https://docs.armbian.com/Developer-Guide_User-Configurations/).
Create \`userpatches/kernel/archive/sunxi-7.3/zzzz-avaota-a1-enable-cpufreq.patch\`, modelled on Armbian's
Cubie A5E patch 1108 (same rails: AXP717 DCDC1 = \`reg_dcdc1\` for cpu0-3, AXP323 DCDC1 = \`reg_dcdc1_323\` for cpu4-7):

\`\`\`diff
--- a/arch/arm64/boot/dts/allwinner/sun55i-t527-avaota-a1.dts
+++ b/arch/arm64/boot/dts/allwinner/sun55i-t527-avaota-a1.dts
@@
 #include "sun55i-a523.dtsi"
+#include "sun55i-a523-cpu-opp.dtsi"
@@
+&cpu0 { cpu-supply = <&reg_dcdc1>; };
+&cpu1 { cpu-supply = <&reg_dcdc1>; };
+&cpu2 { cpu-supply = <&reg_dcdc1>; };
+&cpu3 { cpu-supply = <&reg_dcdc1>; };
+&cpu4 { cpu-supply = <&reg_dcdc1_323>; };
+&cpu5 { cpu-supply = <&reg_dcdc1_323>; };
+&cpu6 { cpu-supply = <&reg_dcdc1_323>; };
+&cpu7 { cpu-supply = <&reg_dcdc1_323>; };
\`\`\`
(Write it as a real patch with context lines, or generate it with \`./compile.sh kernel-patch\`.
The \`@@\` markers above are placeholders.)
This draft has **not** been test-applied. Check the label names \`reg_dcdc1\` and \`reg_dcdc1_323\` in the
Avaota dts first; they match mainline master as of today.

Optional later: copy the Cubie A5E thermal backstop (1109) for the Avaota-A1 if stress tests run hot.

### Step 3. Build and install
\`\`\`
./compile.sh kernel BOARD=avaota-a1 BRANCH=edge
\`\`\`
Copy the resulting \`linux-image-edge-sunxi64_*.deb\` (and dtb/headers debs if produced) to the board, then
\`sudo dpkg -i linux-image-edge-sunxi64_*.deb linux-dtb-edge-sunxi64_*.deb\` and reboot.
If the board does not boot, boot the old kernel / restore the backup.

### Step 4. Verify
\`\`\`
ls /sys/devices/system/cpu/cpu0/cpufreq/
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_available_frequencies
cat /sys/devices/system/cpu/cpu4/cpufreq/scaling_available_frequencies
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
sudo cpupower frequency-info
sudo dmesg | grep -i -E 'cpufreq|opp|speed|cpu-ccu|polyphas'
cat /sys/kernel/debug/clk/clk_summary | grep -E 'cpu-l|cpu-b|dsu'
for z in /sys/class/thermal/thermal_zone*; do echo "$z $(cat $z/type) $(cat $z/temp)"; done
\`\`\`
Expected: two cpufreq policies (cpu0-3 and cpu4-7). Little cluster up to 1416 MHz on most bins; big cluster up to
1800 MHz on speed0-4, 1584 MHz on speed5/6. The exact list depends on the chip's speed bin.

Benchmarks (same commands as the baseline):
- Baseline at 768 MHz: sysbench single-thread **385.75 events/s**, 8 threads **2796.89 events/s**.
- Run again with the default governor, then with \`performance\`:
  \`echo performance | sudo tee /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor\`
- Rough upper bound if performance scaled linearly with clock (estimate, not a measurement):
  single thread on a big core at 1800 MHz ≈ 2.34x → ~900 events/s; 8 threads with 4 cores at 1416 and 4 at
  1800 MHz ≈ 2.1x → ~5850 events/s. Real results will be lower if memory or the 768 MHz DSU limits scaling.
- Stress test: \`stress-ng --cpu 8 --timeout 10m\` while logging temperatures every few seconds; stop if it
  approaches 100 °C.

### Step 5. Report back
If it works, this is a good community contribution: an Avaota-A1 version of Armbian's Cubie A5E enable patch,
plus test results (speed bin, available frequencies, sysbench before/after, temperatures). Upstreaming still
depends on Przywara's CPU clock series and the poly-phase regulator series being merged.

## 7. Not verified
- Whether David's installed 7.3.11 kernel actually contains the Armbian cpufreq patches (depends on its build date).
- The draft Avaota DT patch was not test-applied to a kernel tree.
- The speed bin of David's chip is unknown.
- linux-next was checked at the 2026-12-21 snapshot only.
