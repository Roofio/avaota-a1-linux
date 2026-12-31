# Avaota-A1: Getting Started with Armbian (microSD + Serial Console)

Tested on a Pine64 Yuzuki Avaota-A1 (4GB RAM / 32GB eMMC) on Dec 28, 2026.

## What you need

- Avaota-A1 board
- 12V DC power supply, center-positive, 5.5 x 2.1 mm barrel plug, at least 2A
- microSD card, 8GB or larger (16–32GB recommended)
- Optional: USB-to-TTL serial adapter set to 3.3V (tested with an FT232RL)
- Optional: Ethernet cable, or use Wi-Fi during setup

## 1. Download the image

Get an image from the official Armbian board page: https://www.armbian.com/boards/avaota-a1

Tested image: `Armbian_community_26.11.0-trunk.181_Avaota-a1_trixie_edge_7.3.11_minimal.img.xz`
(Debian 13 Trixie Minimal, kernel 7.3.11-edge, build of Dec 27, 2026)

SHA256 of the .img.xz: `26aa0250ad82b17c7a555b5b0e7a6429178e2206c381462649b37b1030cc2198`

## 2. Flash the microSD card

Use balenaEtcher (Windows, macOS, Linux): Flash from file, pick the image, pick the card, Flash.
On Windows, writing to a card needs administrator rights, so approve the prompt.

## 3. Set up the power supply

If you use an adjustable supply, set it to exactly 12.0V with nothing connected before plugging into the board.
Use a 5.5 x 2.1 mm tip, and do not use a reverse-polarity adapter. The board wants center-positive.

## 4. Connect the serial console (optional but recommended)

The debug console is UART0 on the 40-pin header:

| Adapter | Avaota-A1 header |
| --- | --- |
| GND | Pin 6 (GND) |
| RX | Pin 8 (UART0 TX, PB9) |
| TX | Pin 10 (UART0 RX, PB10) |
| VCC | Not connected |

- Set the adapter's voltage jumper to 3.3V.
- Leave VCC unconnected. The 12V supply powers the board.
- Terminal settings: 115200 baud, 8 data bits, no parity, 1 stop bit, no flow control. PuTTY defaults to 9600, which gives garbage.
- Note: Pine64's 40-pin diagram does not list UART0-TX on pin 8 and labels it GPIOE11; the pin is actually PB9 (UART0 TX).
- Tip: plugging the adapter into USB before powering the board back-powers it through the RX pin (an LED lights faintly). Power the board first, or connect the adapter's TX wire after the board is on.

## 5. First boot

Insert the card with power off, then connect 12V. The board boots from microSD before eMMC.

Expected serial output: U-Boot SPL, DRAM 4096 MiB, "Trying to boot from MMC1", U-Boot loads `/boot.scr` and `sun55i-t527-avaota-a1.dtb`, then "Starting kernel".

Harmless messages you can ignore:
- `ERROR: reserving fdt memory region failed (addr=43000000 size=5000000 flags=4): -17`
- A few garbage characters right after "Starting kernel"

## 6. First-run setup

- On serial, Armbian asks "The first-run setup runs on /dev/tty1. Continue it here?" Answer `y`. (If you answer no, type `exit` or reboot to get it back.)
- Set a root password, create a user, connect to Wi-Fi if needed, and optionally import SSH keys from your GitHub username.
- "Install to another drive?": choose "keep running from this media" to stay on microSD. The other option copies the system to eMMC (`/dev/mmcblk2`).

## 7. Update the system

```
sudo apt update && sudo apt upgrade
sudo reboot
```

- Unpacking `linux-headers-edge-sunxi64` is slow on microSD (lots of small files) and it compiles the Wi-Fi driver on the board. Let it finish; don't power off.
- `ln: failed to create symbolic link '/boot/uInitrd': Operation not permitted` is harmless: `/boot` is FAT32, so Armbian copies the file instead.

## 8. Check it worked

- The login banner shows the kernel (`7.3.11-edge-sunxi64`) and IP address.
- The root partition expands to fill the card on first boot. The banner may show the old size (2.5G); `df -h /` shows the real size.
- The eMMC still holds the factory Android layout (28 partitions) and is not touched when booting from SD.
- SSH in from your PC: `ssh <user>@<board-ip>` (see `02-ssh.md`)
- Log in with the Linux username you created (lowercase). The GitHub name prompt only imports public SSH keys; it is not a login name.
- Armbian's default root password `1234` only works before first-run setup, which makes you change it.

Quick checks:

```
uname -r                 # kernel version
ip -br addr              # network interfaces (wlan0, end0, end1)
```

To move to kernel 7.4 and keep 7.3 as a fallback, see `09-upgrade-to-7.4.md`.


To see your chip's factory speed grade and the maximum CPU and GPU speeds Allwinner approves for it, see `10-check-your-chip-grade.md`.

## Verified on this board

| Item | Status |
| --- | --- |
| Boot from microSD | Works |
| 4GB RAM detected | Works (3.82G usable) |
| Serial console (UART0) | Works |
| Wi-Fi | Works (connected during setup) |
| Root filesystem auto-expand | Works |
| apt upgrade + reboot (kernel package 27.2.0-trunk.2, kernel 7.3.11-edge) | Works |
| Kernel 7.4.0-edge-sunxi64 (self-built, Dec 29, 2026) | Works, see `09-upgrade-to-7.4.md` |
| Wi-Fi (aic8800-sdio driver, rebuilt by DKMS on upgrade) | Works after upgrade |
| Both Ethernet ports detected (`end0`, `end1`) | Detected; both later tested with cables, see `06-ethernet.md` |
| CPU frequency scaling | Not on by default (cores fixed at 768 MHz). Works with our overlay: see `03-cpu-frequency-scaling.md` (little cores up to 1416 MHz, big cores up to 1800 MHz) |
| CPU clock without the overlay (fixed by firmware) | 768 MHz on both clusters (`cpu-b`, `cpu-l`) and DSU, from `/sys/kernel/debug/clk/clk_summary` |
| CPU benchmark (`sysbench cpu`) | At 768 MHz: 385.75 events/s on 1 thread, 2796.89 on 8 threads. With scaling on: 710.35 on 1 thread, 5967.74 on 8 threads; 65°C peak after 30 s all-core load |
| Benchmarks vs Raspberry Pi 4 / Pi 5 | See `08-benchmarks.md`. 7-Zip all cores: 8,328 MIPS (published: Pi 4 about 5,640, Pi 5 about 11,830). Memory copy 2,848 MB/s. eMMC sequential read 85.9 MB/s, write 88.5 MB/s. Wired iperf3 on `end1` reached only about 70-120 Mbit/s even though the link is 1 Gbps (cause not yet known) |
| SSH over Wi-Fi | Works (`ssh <user>@192.168.2.32`), reconnects automatically after `sudo reboot`; serial adapter no longer needed |
| CPU temperature sensor | Works (44°C idle, from Armbian login banner) |
| 8 CPU cores detected | Works (`sun55i-t527 (8)` in fastfetch) |
| GPU driver (panfrost) | Loads: Mali-G57, 1 shader core, 432 MHz on the stock kernel, `/dev/dri/renderD128` present |
| GPU frequency scaling | Not in the stock kernel. Works with our patched 7.4 kernel (`upstream/gpu-clk/`): 150-600 MHz, 14.54 fps heavy shader at 600 MHz, throttles above 90 °C |
| GPU benchmark (432 MHz, offscreen 1920x1080) | Heavy fractal shader 10.47 fps, light shader 88.74 fps, no panfrost errors. The old GPU clock scaling overlay broke the GPU (job timeouts), so it is not used |
| eMMC (factory contents, read-only check) | `mmcblk2`, 29.1G, name UEM, made 03/2024, wear 0x01 (0-10% used). Holds Android 13 (security patch 2023-08), A/B slots, kernel 5.15.119 built by Yuzuki Sep 14 2024 |
| eMMC vs microSD speed (fio, read-only, direct I/O) | eMMC: HS200, 8-bit, 150 MHz: 90.2 MB/s sequential, 5,498 IOPS random 4K. microSD: "SD high-speed" 4-bit 50 MHz (no UHS mode): 19.9 MB/s sequential, 1,183 IOPS random 4K. No mmc errors in dmesg during either test |
| Boot from eMMC (SD removed) | Works. Boot time 10.9 s. See docs/04-emmc.md |
| Bluetooth | Works: scan found 10 devices; paired with a JBL Clip 3 and played music (PipeWire). See docs/05-bluetooth-audio.md |
| Bluetooth audio + 2.4 GHz Wi-Fi | **Bug:** Wi-Fi drops while a Bluetooth speaker is connected on 2.4 GHz. Works fine on 5 GHz Wi-Fi |
| Ethernet `end1` (dwmac-sun55i, 4510000.ethernet) | Works: 1 Gbps full duplex, DHCP address from the router out of the box (`/etc/netplan/10-dhcp-all-interfaces.yaml`). See `06-ethernet.md` |
| 3D rendering (Mesa, headless) | Works: `eglinfo -B` shows `Mali-G57 MC1 (Panfrost)`, OpenGL ES 3.1 / OpenGL 3.1, Mesa 27.0.0 (Armbian build). Wayland/X11 fail only because no desktop is installed |
| Vulkan on GPU | Not available: Mesa 27.0.0 PanVK reports `Mali-G57 not supported`, even with `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1`. Only CPU llvmpipe Vulkan works |
| USB-A, bottom port (USB 2.0 host) | Works: USB 3.0 stick (Micro Center 32GB) detected at 480M on bus 2 (`ehci-platform`), shows up as `sda`. Mount and write work; direct write 5.0-5.5 MB/s (`sudo dd ... oflag=direct`). Same stick on a Windows PC wrote 6.4 MB/s on USB 2.0 and 7.8 MB/s on USB 3.0, so the stick is the bottleneck; direct read 29.2 MB/s (`sudo dd if=/dev/sda of=/dev/null bs=1M count=500 iflag=direct`), normal for USB 2.0 |
| USB-A, top port (USB 3.0) | Off by default. Works after installing the overlay and small driver in `07-usb-top-port.md`: USB 3.0 stick detected at 5000M (41.0 MB/s read) and at USB 2.0 480M (23.1 MB/s read), no interrupt storm |
| Ethernet `end0` (dwmac-sun8i, 4500000.ethernet), port next to HDMI | Works at **100 Mbps only** on this unit (likely a hardware fault on the gigabit-only wire pairs). Use the corner port `end1` for gigabit. See `06-ethernet.md` |
| Onboard SPI TFT LCD | Works on mainline: shows the tty1 login console (verified with a photo, Dec 29, 2026) |

![Avaota-A1 USB-A ports: top (bad) and bottom (good). Both connectors are blue.](images/usb-ports.png)

Both USB-A connectors are blue (USB 3.0 style), so you cannot tell them apart by color. Out of the box, only the **bottom** port works (USB 2.0 speed). The top port is wired only to the USB 3.0 controller, which Armbian leaves off. See `07-usb-top-port.md` to turn it on.

