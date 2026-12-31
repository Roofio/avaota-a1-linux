# Side-by-side PanVK Vulkan 1.3 for Mali-G57 (Valhall v9)

Upstream Mesa PanVK currently rejects Valhall v9 Job Manager GPUs (`Mali-G57 not supported`). This kit builds the community port [`ut-slayer/mesa-panvk-g57`](https://github.com/ut-slayer/mesa-panvk-g57) (Mesa 26.3.0-rc3 base, mainline `panfrost`) as a standalone `libvulkan_panfrost.so` loaded only via `VK_DRIVER_FILES` so stock Armbian Mesa/OpenGL ES remains untouched.

## Usage on the board

1. Cross-compile `libvulkan_panfrost.so` for `aarch64` using the scripts in `build/` (targets Debian trixie / glibc >= 2.38).
2. Copy `libvulkan_panfrost.so`, `run-vulkan.sh`, and a generated `panfrost_icd.json` (from `panfrost_icd.json.in`) into a directory such as `~/panvk-g57/`.
3. Run Vulkan workloads through the wrapper:

```sh
~/panvk-g57/run-vulkan.sh vulkaninfo --summary
```

Expected device summary:
- `deviceName = Mali-G57 MC1`
- `driverName = panvk`
- `apiVersion = 1.3.363`

## Verified tests (Avaota-A1, 7.4.0-edge-sunxi64)

- `tests/vkcompute-test 20`: 20/20 rounds (1M uint32 buffer per round), 0 errors.
- `tests/vkgfx-test 200`: 200/200 offscreen clear+triangle frames, 0 bad frames, 0 timeouts.
- `dEQP-VK.api.smoke.*`: 8/8 passed (100%).
- `vkmark --winsys headless`: score 1324 across 13 scenes.
- System Mesa (`eglinfo`, OpenGL 3.1 / ES 3.1) unaffected.
