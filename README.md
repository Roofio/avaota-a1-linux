# avaota-a1-extras

Companion userspace tools, Vulkan 1.3 (PanVK) side-by-side build kit, chip speed-grade inspector, and opt-in experimental GPU tooling for the **Yuzuki Avaota-A1** (Allwinner A527/T527, `sun55i`, Mali-G57 MC1) running Armbian `sunxi-7.4`.

Kernel and devicetree fixes (GPU `ccu_maskdiv` clock model, universal 150–600 MHz GPU OPP table, and 90 °C thermal cooling with 2 °C hysteresis) belong upstream in `armbian/build` and mainline Linux—this repository holds only userspace and opt-in local extras that do not belong in the Armbian kernel tree.

## Contents

| Directory | Purpose |
|---|---|
| `panvk-g57/` | Side-by-side Mesa PanVK Vulkan 1.3 cross-build scripts (`ut-slayer/mesa-panvk-g57`), ICD wrapper (`run-vulkan.sh`), and compute/graphics smoke tests. Leaves stock Armbian Mesa/Panfrost untouched. |
| `speedbin/` | Read-only efuse speed-grade inspector (`avaota-speedbin.sh`) reporting factory CPU speed bin, GPU bin, `vdd-gpu-sys` voltage, and Allwinner-approved max clocks. |
| `docs/` | Hardware guides, benchmarks, efuse speed-grade tables, Vulkan setup, and GPU/CPU/Wi-Fi research notes (`00`–`13` + `research-*`). |
| `gpu696/` | Opt-in out-of-tree module (`gpu696.ko`) and grade-gated systemd service to enable 696 MHz on bin-approved chips (bins 1, 2, 3, 4, 5, 21, 31 at >= 920 mV). |

## Requirements

- Yuzuki Avaota-A1 running Armbian `7.4.0-edge-sunxi64` with the `sun55i-a523` GPU clock/OPP patches applied.
- Mali-G57 MC1 (`panfrost` 1.7.0, `/dev/dri/card1` + `/dev/dri/renderD128`).
