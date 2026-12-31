# Vulkan on the Avaota-A1 (Mali-G57)

Status: **Step 1 done (2026-12-29, about 5:55 PM ET): read-only checks only.** Nothing was installed,
changed or rebooted on the board.

## What is Vulkan?

Vulkan is a way for programs (mostly games, emulators, and some video and 3D apps) to talk to the
graphics chip (GPU). It is newer and lower-level than OpenGL. On this board the GPU is an Arm
**Mali-G57 MC1**. Its open-source OpenGL driver is called **Panfrost**, and that already works.
The matching open-source Vulkan driver is called **PanVK**, and both come inside **Mesa**, the
Linux graphics library package.

## Step 1: what the board has now

Checked over SSH on 2026-12-29. All commands were read-only.

| Item | What we found |
| --- | --- |
| System | Armbian 27.2.0-trunk.2 trixie (Debian 13), kernel 7.4.0-edge-sunxi64 |
| Mesa version | `27.0.0~git202610251245.e737139f66-2+armbian2~trixie` (Armbian's build of Mesa 27 development code from Oct 25, 2026) |
| Vulkan driver package | `mesa-vulkan-drivers` **is installed** (same version), and it includes the PanVK driver (`/usr/share/vulkan/icd.d/panfrost_icd.json`, `libvulkan_panfrost.so`) |
| Vulkan loader / tools | `libvulkan1` 1.4.309.0-1, `vulkan-tools` 1.4.304.0+dfsg1-1 (`vulkaninfo`, `vkcube`), `mesa-utils` 9.0.0-2+b2 (`glxinfo`, `eglinfo`) |
| Kernel GPU driver | `panfrost` loaded; GPU reported as `mali-g57 id 0x9091` |
| GPU device files | `/dev/dri/card1` and `/dev/dri/renderD128` = GPU (panfrost); `/dev/dri/card0` = display engine |
| OpenGL (Panfrost) | Works: `eglinfo` reports "Mali-G57 MC1 (Panfrost)", OpenGL 3.1 and OpenGL ES 3.1, Mesa 27.0.0 |
| Desktop | No desktop installed or running (no Xorg/Wayland, no lightdm, no XFCE packages), so `glxinfo -B` has no display to use. Not needed for this check. |
| `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER` | Not set anywhere |

### The key result

`vulkaninfo --summary` finds the Mali-G57 but PanVK refuses it:

```
WARNING: [../src/panfrost/vulkan/panvk_physical_device.c:474] Code 0 : Mali-G57 not supported (VK_ERROR_INCOMPATIBLE_DRIVER)
...
GPU0:
	deviceName         = llvmpipe (LLVM 19.1.7, 128 bits)
	driverName         = llvmpipe
```

The only Vulkan device listed is **llvmpipe**, which is Mesa's software Vulkan that runs on the CPU,
not the GPU. Running the same command with `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1` gives exactly the
same result.

### Why: PanVK does not support this GPU generation yet

Mesa names GPU generations by "architecture" number. The Mali-G57 is **Valhall v9**, and it uses the
older "Job Manager" (JM) way of sending work to the GPU. Newer Valhall chips (G610 and up, v10+) use
"CSF" instead.

In Mesa's PanVK source (`src/panfrost/vulkan/panvk_physical_device.c`), the list of accepted
generations on current Mesa (checked in 25.0 through 26.3.2 and main, Dec 2026) is:

- v10, v12, v13: supported, no flag needed
- v6, v7 (Bifrost), v11, v14: experimental, load only with `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1`
- **everything else, including v9: "not supported"**

So the flag does nothing for the G57, and a newer Mesa package will not help either. Mesa's own
[Panfrost driver page](https://docs.mesa3d.org/drivers/panfrost.html) lists Vulkan for G57/G68 (v9)
as blank, while v10 and newer show Vulkan 1.4.

Other facts from the research:

- PanVK was never conformant on v9. The Khronos conformance listings for "Mesa PanVK" are all on the
  **Mali-G610** (v10): Vulkan 1.1 (April 2025), Vulkan 1.2 (May 2025), Vulkan 1.4 (August 2025).
  [Khronos conformant products](https://www.khronos.org/conformance/adopters/conformant-products/vulkan)
- Collabora, July 29, 2025: "...the first generation of Valhall (V9) which is currently completely
  lacking support." [PanVK now supports Vulkan 1.4](https://www.collabora.com/news-and-blog/news-and-events/panvk-now-supports-vulkan-1.4.html)
- Collabora, April 14, 2025: PanVK became Vulkan 1.1 conformant on the Mali-G610, from Mesa 25.0.2.
  [PanVK is officially Vulkan 1.1 conformant](https://www.collabora.com/news-and-blog/news-and-events/panvk-is-officially-vulkan-11-conformant.html)
- PanVK's JM code is written for Bifrost (v6/v7) only. v9 uses different hardware descriptors, so
  supporting it is a real port, not a one-line switch. See the community write-up
  [why-v9-is-a-port.md](https://github.com/Noysz/panvk-g99-jm/blob/main/docs/why-v9-is-a-port.md).
- Community ports exist, mostly for Android phones with the Mali vendor kernel driver (kbase), for
  example [Noysz/panvk-g99-jm (FourFectVK, Mali-G57 MC2)](https://github.com/Noysz/panvk-g99-jm),
  which is experimental and not conformant. A few small projects mention mainline panfrost on Linux,
  but none is established or reviewed. No upstream Mesa merge request adding v9 JM support was found.

### Package versions available (apt)

| Source | mesa-vulkan-drivers version | Helps v9? |
| --- | --- | --- |
| Installed (Armbian beta) | 27.0.0~git202610251245 | No (tested: "Mali-G57 not supported") |
| Debian trixie-backports | 26.1.6-1~bpo13+1 | No, and it is older than what is installed |
| Debian trixie | 25.0.7-2+deb13u1 | No, and it is older than what is installed |

## Candidate paths, safest first

1. **Do nothing to Mesa; keep OpenGL/Panfrost (safest).** The GPU already works for OpenGL and
   OpenGL ES through Panfrost. Vulkan programs that can fall back to OpenGL still work.
   Risk: none. Vulkan itself stays unavailable on the GPU.
2. **Debian or backports Mesa package.** Not useful: both are older than the installed Mesa and
   neither supports v9. Downgrading Mesa could also disturb the working OpenGL driver. Not recommended.
3. **Build newer upstream Mesa from source** (on the board, or cross-compiled in WSL under
   `<workspace>`). Not useful on its own: current upstream Mesa still rejects v9.
   Cost if ever needed: roughly 2-4 GB of disk and 30-90 minutes to build on the board (estimate).
4. **Build a community PanVK v9 port, installed side by side** (its own folder, loaded only when a
   test asks for it with `VK_DRIVER_FILES=...`), leaving the system Mesa untouched.
   This is the only path that could give real Vulkan on this GPU today, but the code is experimental,
   mostly written for Android's kbase driver, and would need porting/checking for Linux panfrost.
   Risk: medium for stability (GPU hangs are possible, fixed by a power cycle), low for the system if
   kept side by side. Time: research and porting, likely days, not hours.
5. **Wait for upstream Mesa** to add v9 JM support, and watch Mesa release notes / merge requests.

## Recommendation

Do not change Mesa packages. The board already has a newer Mesa than Debian or backports offer, and
no packaged Mesa supports Vulkan on the Mali-G57. The sensible next step is a **read-only survey of the
community v9 ports** to see whether any of them works on Linux with the mainline panfrost kernel
driver, and whether it can be built to sit side by side with the system Mesa. Only after that, and
with David's OK, try a side-by-side build.

Undo: nothing to undo for Step 1, because nothing was changed.

## Commands used (read-only)

```
dpkg -l | grep -E 'mesa|vulkan|libgl1|libegl'
ls /usr/share/vulkan/icd.d/
vulkaninfo --summary
PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1 vulkaninfo --summary
eglinfo -B
apt-cache policy mesa-vulkan-drivers
```


## Step 2: survey of community PanVK v9 ports (2026-12-29, about 6:05 PM ET)

Read-only. Nothing was installed, built or changed on the board, and it was not rebooted.
The repositories were only downloaded to the helper computer to read them.

### Short answer

There **are** community versions of PanVK that run Vulkan on the Mali-G57 with the normal Linux
`panfrost` kernel driver, which is the driver our board uses. The best match is a port tested on
**exactly our GPU**: a Mali-G57 MC1 (GPU ID 0x9091) in an Allwinner A523, the same chip family as the
Avaota-A1. None of them is official Mesa, and none is Vulkan-conformant.

### Upstream status

- Mesa merge request [!40244 "Draft: panfrost: WIP: Initial work at enabling Vulkan on G57"](https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/40244)
  by Ashley Smith (Collabora). Opened March 5, 2026, last updated April 23, 2026, still an open draft.
  Its description says it passes all dEQP compute tests and some rasterization tests. It is not merged,
  so released Mesa still says "Mali-G57 not supported".
- No Mesa issue about PanVK on v9 was found.
- Collabora's latest public statement found is still the July 29, 2025 blog post saying v9 "is currently
  completely lacking support". Their recent blog posts are about Kraid (the new Panfrost compiler) and
  Tyr, not v9 Vulkan. [Collabora blog](https://www.collabora.com/news-and-blog/)

### Candidates

| # | Project | Mesa base | Kernel driver it targets | License | Last activity | What works (as reported by the project) | Side-by-side install? |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | [ut-slayer/mesa-panvk-g57](https://github.com/ut-slayer/mesa-panvk-g57) (branch `panvk-v9-26.3`) | Mesa 26.3.0-rc3 | **mainline panfrost**, Linux 6.18 | Mesa's (MIT) | Dec 12, 2026 (report added Nov 7) | On a **Mali-G57 MC1, GPU ID 0x9091, Allwinner A523** (TrimUI Smart Pro S): vulkaninfo works with `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1`; full dEQP-VK 1.4.7.1 run, about 390,400 passes, 0 crashes, about 506 fails (500 are a hardware waiver listed for the G57); vkmark 543 at 1280x720; PPSSPP games at full speed. Not conformant. Says "nothing tested on a multi-core v9 GPU" (ours is MC1, so fine). | Yes, if installed into its own folder and loaded with `VK_DRIVER_FILES`. It keeps the normal library name, so it must not be installed over the system files. |
| 2 | [skiretic/valkyrie](https://github.com/skiretic/valkyrie) ("Valkyrie") | Mesa main, about Dec 2026 (27.0-devel) | **mainline panfrost** | Mesa's (MIT) | Dec 17, 2026 | Built on Collabora's !40244. Tested on a Mali-G77 MC9 (Retroid Pocket 4 Pro): Vulkan 1.3, whole dEQP-VK suite 754,244 passes, 0 crashes, 1 failure (multiview). Says it supports G57/G68/G77, but **G57 is not reported as tested**. Not conformant. Written with AI assistance. | **Yes, designed for it**: builds as `libvulkan_valkyrie.so` with `valkyrie_icd.<arch>.json`, refuses non-v9 GPUs, selectable with `VK_DRIVER_FILES`, hideable with `VK_LOADER_DRIVERS_DISABLE`. |
| 3 | [skiretic/rp4pro-mesa](https://github.com/skiretic/rp4pro-mesa) | Mesa main, Dec 2026 | mainline panfrost | Mesa's (MIT) | Dec 6, 2026 | Earlier stage of the same Valkyrie work (includes Ashley Smith's G57 commit). | Standard library name; superseded by Valkyrie. |
| 4 | [t70-pro-multi-os/mesa](https://github.com/t70-pro-multi-os/mesa) (branch `t70pro`) | Mesa main, 27.0.0-devel | **mainline panfrost** (designed for it) | Mesa's (MIT) | Dec 21, 2026 | Mali-G57 MC2 (Teclast T70 Pro). Its own report says "Nothing was run on the device"; tested only with a fake GPU (drm-shim). | Could be, from its own folder. |
| 5 | [m8l8th814n-eng/mesa-gs101](https://github.com/m8l8th814n-eng/mesa-gs101) | Mesa 26.3 git, Aug 2026 | mainline panfrost (plus kernel patches for G78/G77) | none stated | Oct 14, 2026 | Early: compute, and clear-only rendering; "vkcube renders on G78" in a commit message. Draws were stubbed in the README. | Patches only. |
| 6 | [a776058959/atom-panvk-v9-lab](https://github.com/a776058959/atom-panvk-v9-lab) | not stated | mainline panfrost (MT6875) | none stated | Dec 24, 2026 | Build experiments only; patches just switch v9 on in the build. No results. | n/a |
| 7 | [Noysz/panvk-g99-jm](https://github.com/Noysz/panvk-g99-jm) (FourFectVK) | Mesa 26.3-devel | **Android kbase** (`/dev/mali0`) | none stated | Nov 13, 2026 | Mali-G57 MC2 phone: compute, offscreen triangle, some games via Winlator/DXVK. Not conformant. | Android builds; would need porting to panfrost. |
| 8 | [zenithblue-oss/panvk-kbase-android](https://github.com/zenithblue-oss/panvk-kbase-android) | Mesa 27.0-devel | **Android kbase** | mixed, mostly MIT | Dec 27, 2026 | Claims v9 (G57, G78) with Vulkan 1.4 on Android. | Android only. |
| 9 | [JimVulkan/mali-panvk](https://github.com/JimVulkan/mali-panvk) | Mesa 27.0-devel | **Android kbase** (its "Linux/glibc" build also opens `/dev/mali0`) | MIT | Dec 16, 2026 | G57, G68, G77, G78 phones, Vulkan 1.4. | Linux package installs beside Mesa, but needs kbase. |
| 10 | [MineGraph-bilibili/panvk-JM-kirin](https://github.com/MineGraph-bilibili/panvk-JM-kirin) | Mesa 27.0-devel (from JimVulkan) | Android kbase | MIT | Nov 25, 2026 | Kirin phones. | kbase only. |
| 11 | [apexspan-svg/mesa-panvk-mali-g57](https://github.com/apexspan-svg/mesa-panvk-mali-g57) | Mesa 26.x | Android kbase (Termux) | MIT | Oct 1, 2026 | G57 MC2: offscreen rendering, vkmark; presentation still in progress. | kbase only. |
| 12 | [Vtgamer998/PanVK-v9-Driver](https://github.com/Vtgamer998/PanVK-v9-Driver) | own code + Mesa 26.2 compiler | Android kbase (Winlator) | none stated | Aug 24, 2026 | Incomplete, "may cause GPU JOB_READ_FAULT". | No. |

Forum searches (Armbian, Radxa, Orange Pi) found no reports of PanVK working on an A523/A527 board.

### Ranking for our board

1. **ut-slayer/mesa-panvk-g57**: only port with published results on our exact GPU and chip family, on mainline panfrost.
2. **Valkyrie**: newest and cleanest side-by-side design, but tested only on the G77. Good fallback.
3. **t70-pro-multi-os/mesa**: targets panfrost and the G57, but no hardware results published.
4. The Android kbase ports (Noysz, zenithblue, JimVulkan, and others): wrong kernel driver for our board.

Note: the ut-slayer commits are authored by "Juan Manuel López Carrillo", the same name as the author of
the GPU clock series our GPU patches are based on. That is only an observation from the git history.

### Proposed Step 3 (needs David's OK; nothing done yet)

Goal: build the ut-slayer port as a separate Vulkan driver and try it on the board without touching
the system Mesa.

1. **Where:** cross-compile in WSL Ubuntu-24.04 on the build PC, all files under
   `panvk-g57/\`. WSL currently has gcc, python3 and rustc, but not meson, ninja,
   the ARM64 cross compiler or Mesa's build libraries, so those would need installing in WSL first.
   `/srv/a1k` is not mounted and would be left alone. Building on the board is possible (8 cores,
   24 GB free) but slower and needs build packages installed there.
2. **Build:** clone the repo at commit `211fd78`, configure with
   `-Dvulkan-drivers=panfrost -Dgallium-drivers= -Dplatforms=wayland,x11`, and build only the Vulkan
   driver. Copy to the board into a new folder such as `~/panvk-g57/` (library plus a small
   ICD `.json` file that points to it).
3. **Test (read-only for the system):**
   `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1 VK_DRIVER_FILES=~/panvk-g57/panfrost_icd.json vulkaninfo --summary`
   then an offscreen test. Success = the Mali-G57 is listed instead of llvmpipe.
4. **Estimate:** about 2-4 GB of disk in `panvk-g57/\`, about 50 MB on the board;
   roughly 1-2 hours including WSL build tools and fixing build issues (estimate).
5. **Risks:** experimental driver; a GPU hang is possible and is cleared by a power cycle. The board's
   panfrost is version 1.7.0, newer than the 1.6 the port was tested with, which should be fine but is
   untested. Because nothing is installed system-wide, OpenGL and the desktop are not affected.
6. **Undo:** delete `~/panvk-g57/` on the board and `panvk-g57/\` on the PC.
   Nothing else changes.

If the ut-slayer build fails or does not run on our board, try Valkyrie next, the same way.


## Step 3: build and try the community PanVK G57 driver (2026-12-29, about 6:00-6:17 PM ET)

**Result: Vulkan now runs on the Mali-G57 GPU.** `vulkaninfo` lists the Mali-G57 MC1 through the
new driver, and a headless compute test ran 20 rounds with 0 errors. The system Mesa was not changed.

### What was built

- Source: [ut-slayer/mesa-panvk-g57](https://github.com/ut-slayer/mesa-panvk-g57), commit `211fd78`
  (Mesa 26.3.0-rc3 plus the Mali-G57 v9 port).
- Built in WSL Ubuntu-24.04 on the build PC, in the Linux-native folder `/root/vulkan-build` (faster than
  building on the F: drive). Sources, outputs, logs and build settings were copied to
  `panvk-g57/\` (`src\`, `out\`, `logs\`, `build-info\`, `test\`, `results\`).
- Only the Vulkan driver was built (`libvulkan_panfrost.so`, about 19.8 MB stripped). It includes the v9 code.
- Cross-compiled for arm64 against Debian trixie libraries (a small "sysroot" made from trixie packages).
  The driver needs glibc 2.38 or newer; the board has 2.41. All its libraries were found on the board.
- Built with X11 support only (no Wayland): WSL's Wayland tools are older than this Mesa expects.
  That does not matter for headless tests.
- Nothing was installed in WSL except build tools: meson (upgraded to 1.13.1 with pip), ninja-build,
  gcc/g++-aarch64-linux-gnu, bison, flex, python3-mako/yaml/packaging, libwayland-bin, glslang-tools,
  libdrm-dev, llvm-19-dev, libclang-19-dev, clang-19, libclc-19-dev, libllvmspirvlib-19-dev (plus their
  dependencies). `/srv/a1k` was not touched. Nothing was installed on the board.

### What is on the board

Folder `~/panvk-g57/` (about 38 MB):

| File | What it is |
| --- | --- |
| `libvulkan_panfrost.so` | The experimental PanVK driver for the Mali-G57 |
| `panfrost_icd.json` | Tells Vulkan where that driver is (`~/panvk-g57/libvulkan_panfrost.so`) |
| `run-vulkan.sh` | Small helper that starts a program with this driver |
| `test/` | Headless compute test (`vkcompute-test`, source, shader) |
| `*.txt` | Saved test output |

### How to run a Vulkan program with this driver

```
~/panvk-g57/run-vulkan.sh vulkaninfo --summary
```

The helper sets two things only for the program it starts:

- `VK_DRIVER_FILES=~/panvk-g57/panfrost_icd.json` picks this driver instead of the system one.
- `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1` is required because this port marks v9 as experimental.

Without the helper, programs keep using the system Mesa, which still says "Mali-G57 not supported"
and falls back to llvmpipe (software).

### Results

1. `~/panvk-g57/run-vulkan.sh vulkaninfo --summary`:
   ```
   GPU0:
       apiVersion         = 1.3.363
       deviceName         = Mali-G57 MC1
       driverName         = panvk
       driverInfo         = Mesa 26.3.0-rc3 (git-211fd78b42)
   ```
   It prints "panvk is not a conformant Vulkan implementation, testing use only." That is expected.
2. Headless compute test (`test/vkcompute-test 20`): a compute shader fills 1 million numbers
   (4 MiB) and the CPU checks every value. 20 rounds, 0 wrong values. With the system driver the same
   test finds no GPU.
3. `vkcube --wsi display --c 300` crashed (segmentation fault) before drawing anything. It crashed the
   same way with the system driver, so this is a vkcube/display problem on this headless setup, not the
   new driver. **Drawing graphics (vkcube, games) has not been tested yet.**
4. Kernel log: no panfrost faults, timeouts or errors during the tests. The board stayed up.
5. Afterwards, `eglinfo` still shows "Mali-G57 MC1 (Panfrost)" (OpenGL 3.1, Mesa 27.0.0).
   The system Mesa files are unchanged (same sha256 before and after), and the four kernel package
   holds are unchanged.

### Undo

Delete the folder. Nothing else was changed:

```
rm -rf ~/panvk-g57
```

### Next ideas

- Test graphics: an offscreen triangle/clear test, or vkcube with a display or desktop.
- Try a small set of Vulkan conformance tests (dEQP-VK) if worth the download.


## Step 4: graphics tests without a display (2026-12-29, about 6:17-6:55 PM ET)

Goal: check that the side-by-side PanVK driver can actually draw, not just compute.
Same rules as Step 3: the driver and all test programs stay in `~/panvk-g57/`,
and every test is started through `run-vulkan.sh`. No reboot.

### 1. Offscreen triangle test

New test `test/vkgfx-test.c` (source also in `vulkan\results\vkgfx-test.c`). It needs no screen:

- Makes a 256x256 image in GPU memory and clears it to dark blue, RGB (26, 51, 153).
- On even frames it draws a triangle with red, green and blue corners (smooth shading).
  Odd frames are clear only.
- Copies the image back to the CPU and checks every frame:
  - the 4 corners are the clear color,
  - the center pixel is a triangle color on triangle frames and the clear color on clear-only frames,
  - no pixel was left unwritten,
  - the triangle covers about the expected number of pixels.
- Saves frame 0 as `triangle.ppm`. Each GPU wait gives up after 10 s.

Build on the board:

```
cd ~/panvk-g57/test
gcc -O2 -Iinclude vkgfx-test.c -l:libvulkan.so.1 -lm -o vkgfx-test
../run-vulkan.sh ./vkgfx-test 200 triangle.ppm
```

Result:

```
frame 0 (clear+triangle): corner=(26,51,153) center=(115,71,69) triangle_pixels=10818 untouched=0 ok
frame 1 (clear only): corner=(26,51,153) center=(26,51,153) triangle_pixels=0 untouched=0 ok
RESULT: 200 frames, 0 bad frames, 0 timeouts, avg triangle pixels 10818 (expected about 10813)
```

- 200 frames: 0 bad frames, 0 timeouts, about 5 s.
- A longer run of 1000 frames also had 0 bad frames and 0 timeouts, about 26 s.
- The picture is correct: a red/green/blue triangle on a blue background.
  Saved as `vulkan\results\triangle.ppm` and `vulkan\results\triangle.png`.

### 2. dEQP-VK (Vulkan conformance tests), small subset

Cross-built in WSL from VK-GL-CTS tag `vulkan-cts-1.4.7.2`, target `vulkan_headless`
(no window system needed). Configure took about 20 s, the build about 8 minutes on 16 cores.
The binary and its data files (about 95 MB) are in `~/panvk-g57/deqp/`.

Each group ran with a timeout. Counts come from the dEQP summary and the .qpa logs.

| Group | Tests | Pass | Fail | Not supported | Crash | Time |
| --- | --- | --- | --- | --- | --- | --- |
| `dEQP-VK.api.smoke.*` | 8 | 8 | 0 | 0 | 0 | 2 s |
| `dEQP-VK.api.info.*` | 10490 | 7801 | 0 | 2689 | 0 | 15 s |
| `dEQP-VK.memory.allocation.basic.*` | 102 | 102 | 0 | 0 | 0 | 14 s |
| `dEQP-VK.draw.renderpass.simple_draw.*` | 4 | 4 | 0 | 0 | 0 | 1 s |
| `dEQP-VK.draw.renderpass.basic_draw.*` | 331 | 155 | 0 | 176 | 0 | 10 s |
| `dEQP-VK.pipeline.monolithic.misc.*` | 13 | 8 | 0 | 5 | 0 | 2 s |
| **Total** | **10948** | **8078** | **0** | **2870** | **0** | |

"Not supported" means the test needs a feature this GPU/driver does not offer, so dEQP skips it.
It is not a failure. Reasons found in the logs:

- api.info: VK_KHR_extended_flags (2296), VK_KHR_fragment_shading_rate (370), Vulkan 1.4 tests (5),
  Android-only tests (3), one profile test.
- draw basic_draw: geometryShader (128), multiDrawIndirect (48).
- pipeline misc: geometry or tessellation shaders, vertexPipelineStoresAndAtomics.

Logs: `vulkan\results\results-step4\` (the .txt summaries and .qpa logs).

### 3. vkmark (optional benchmark)

Debian trixie has vkmark 2025.01. Instead of installing it, the vkmark package and its 5 extra
libraries were downloaded with `apt-get download` and unpacked into `~/panvk-g57/vkmark/root/`.
Nothing was installed system-wide.

- `--winsys kms`: "Failed to find a connected drm connector" (no monitor attached).
- `--winsys headless`: ran all scenes, **vkmark Score: 1324**.
  Examples: clear 3418 FPS, cube 2366 FPS, vertex 1348 FPS, effect2d blur 180 FPS.
  (The port author's reported 543 was on a different device/setup, so the numbers are not directly comparable.)

### Temperature and kernel log

- Before: GPU about 60 °C, CPU about 62 °C.
- Highest seen: GPU about 69 °C, CPU about 72 °C (right after vkmark).
- Kernel log: no new messages at all during Step 4, and no panfrost faults, timeouts or hangs.
  The board stayed up the whole time.

### System unchanged

- `/usr/lib/aarch64-linux-gnu/libvulkan_panfrost.so` sha256 still `0e2f464d...`.
- `/usr/share/vulkan/icd.d/panfrost_icd.json` sha256 still `5879dbf1...`.
- Holds unchanged: linux-dtb-edge-sunxi64, linux-headers-edge-sunxi64, linux-image-edge-sunxi64,
  linux-u-boot-avaota-a1-edge. vkmark is not installed system-wide.
- `~/panvk-g57` is now about 273 MB (dEQP and vkmark added). `rm -rf ~/panvk-g57` still undoes everything.

### Next ideas

- Run more dEQP groups (compute, texture, renderpass) for a wider picture.
- Try Vulkan with a real display or desktop (HDMI monitor, or a Wayland/X session).
