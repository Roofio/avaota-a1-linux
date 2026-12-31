# Vulkan 1.3 (PanVK) on Mali-G57

Stock Mesa's PanVK driver currently rejects Arm Valhall v9 Job Manager GPUs (`Mali-G57 not supported`) and falls back to `llvmpipe` (CPU software rendering), even with `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1`.

To get hardware Vulkan 1.3 today without breaking stock OpenGL / Panfrost, install the community port [`ut-slayer/mesa-panvk-g57`](https://github.com/ut-slayer/mesa-panvk-g57) **side-by-side** and load it per-command via `VK_DRIVER_FILES`.

## Prerequisites

- Armbian trixie (`glibc >= 2.38`), kernel `7.4.0-edge-sunxi64` with `panfrost` loaded (`/dev/dri/card1`, `/dev/dri/renderD128`).
- `vulkan-tools` installed on the board (`sudo apt install vulkan-tools`).

## Build & Install Side-by-Side

1. **Cross-compile `libvulkan_panfrost.so`** for `aarch64` using the scripts in [`panvk-g57/build/`](../panvk-g57/build/) (builds only the PanVK Vulkan ICD from `ut-slayer/mesa-panvk-g57`, Mesa 26.3.0-rc3 base).
2. **Copy to a local folder on the board** (e.g. `~/panvk-g57/`):
   - `libvulkan_panfrost.so`
   - `panvk-g57/run-vulkan.sh`
   - `panfrost_icd.json` (generated from `panvk-g57/panfrost_icd.json.in` with `@INSTALL_DIR@` replaced by `/home/<user>/panvk-g57`)
3. **Verify:**
   ```bash
   ~/panvk-g57/run-vulkan.sh vulkaninfo --summary
   ```
   You should see:
   ```text
   GPU0:
       apiVersion         = 1.3.363
       deviceName         = Mali-G57 MC1
       driverName         = panvk
       driverInfo         = Mesa 26.3.0-rc3 (git-211fd78b42)
   ```

System Mesa (`eglinfo`, OpenGL 3.1 / ES 3.1) is completely untouched. To uninstall, just delete `~/panvk-g57/`.

## Verified Test Results (Avaota-A1, `7.4.0-edge-sunxi64`)

| Test | Result |
|---|---|
| `vkcompute-test 20` (1M `uint32` compute fill x 20 rounds) | **PASS** — 0 wrong values |
| `vkgfx-test 200` (offscreen clear + triangle x 200 frames) | **PASS** — 0 bad frames, 0 timeouts |
| `dEQP-VK.api.smoke.*` | **8/8 PASS (100%)** |
| `dEQP-VK` extended subset (10,948 tests) | **8,078 pass, 0 fail, 0 crash** (2,870 not supported) |
| `vkmark --winsys headless` (13 scenes) | **Score 1324** (`clear` 3418 FPS, `cube` 2366 FPS) |
| `dmesg` | **0** panfrost/MMU faults or timeouts |

> **Note:** On-screen display WSI (`vkcube` / `vkmark` over X11 or Wayland) is not yet tested on this board; current validation is headless compute + offscreen graphics.
