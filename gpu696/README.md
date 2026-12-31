# Opt-in 696 MHz GPU OPP (Bin-Gated, Experimental)

Universal mainline/Armbian GPU OPPs cap at 600 MHz because higher clocks require efuse speed-bin gating and programming `pll-gpu` with vendor-valid `N >= 50` (`N=58, P=2` -> 696 MHz).

This directory provides an opt-in, local-only kernel module (`gpu696.ko`) and systemd service that enables 696 MHz ~45 seconds after boot only when:
1. `gpu696-gradecheck` confirms an Allwinner-approved GPU bin (`1, 2, 3, 4, 5, 21, 31`) and `vdd-gpu-sys >= 920 mV`.
2. `/etc/gpu696.arm` exists (deleted before loading and re-armed 3 minutes later if GPU temp < 85 °C with 0 errors, so a hang or quick reboot falls back cleanly to 600 MHz).

## Safety notes

- Never unload or reload `gpu696.ko` manually at runtime.
- Disable `gpu696.timer` before switching or upgrading kernels (`gpu696.ko` is built for a specific kernel `vermagic`).
- Do not submit this module to Armbian or mainline Linux; it is an interim local workaround until mainline supports GPU `nvmem-cells` speed binning and `pll-gpu` min-N constraints.
