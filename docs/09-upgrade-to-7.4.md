# Upgrade the Avaota-A1 to kernel 7.4 (keeping 7.3 as a fallback)

Verified 2026-12-29 on Armbian 27.2.0-trunk.2 trixie, booting from eMMC.

Armbian moved its sunxi **edge** kernel to Linux 7.4. On Dec 29, 2026 there was no ready-made 7.4 package for
this board yet, so we built it ourselves. The old 7.3.11 kernel is still on the board and can be switched back
with one command.

## What is different on 7.4

Nothing major for the Avaota-A1. The same Armbian patches are carried over, so the board behaves like it did on
7.3. CPU scaling and the top USB port are still off in the stock kernel, and our two overlays still turn them on.
The GPU clock bug is not fixed in 7.4 (see `research-gpu-dvfs.md`).

## 1. Build the kernel on the PC

The build lives in `<workspace>\kernel-work\a1-kbuild.ext4`. That file is a virtual Linux disk,
mounted inside WSL at `/srv/a1k`. Inside it is an Ubuntu 26.04 build environment with armbian/build.

In WSL, as root:

```
/srv/a1k/enter.sh bash /work/build74.sh > /srv/a1k/build74.log 2>&1
```

`build74.sh` runs:

```
./compile.sh kernel BOARD=avaota-a1 BRANCH=edge RELEASE=trixie KERNEL_CONFIGURE=no KERNEL_BTF=no PREFER_DOCKER=no SHARE_LOG=no SYNC_CLOCK=no ARTIFACT_IGNORE_CACHE=yes KERNEL_GIT=shallow
```

- `KERNEL_BTF=no` skips debug data that needs extra tools. The only side effect is one harmless boot message,
  `systemd[1]: bpf-restrict-fs: Failed to load BPF object`.
- The packages land in `/srv/a1k/armbian-build/output/debs`. A copy is in `kernel-work\7.4-stock`.

## 2. Install it next to 7.3

We did **not** use `dpkg -i`, because that replaces 7.3 and deletes its modules. Instead we unpacked the
packages and copied the files in side by side:

- `/lib/modules/7.4.0-edge-sunxi64/` (drivers)
- `/boot/k74/` holds the 7.4 kernel (`Image`), its boot ramdisk (`uInitrd`) and device tree (`dtb/`)
- `/boot/k73/` holds the same three things for 7.3.11

The two extra drivers were rebuilt for 7.4 on the PC before installing:

- `a523-u2phy` (top USB port) in `/lib/modules/7.4.0-edge-sunxi64/extra/`
- the AIC8800 Wi-Fi/Bluetooth driver in `/lib/modules/7.4.0-edge-sunxi64/updates/dkms/`

The ready-to-copy bundle is `kernel-work\k74-stock.tgz`. The boot ramdisk was made on the board with
`sudo update-initramfs -c -k 7.4.0-edge-sunxi64`.

The top-USB overlay's clock number 182 (`CLK_USB2`) is unchanged on 7.4, so the overlay works as is.

## 3. Switch kernels

```
sudo sh /boot/kswitch.sh k74g    # k74p plus the GPU clock fix and GPU scaling (current)
sudo sh /boot/kswitch.sh k74p    # patched 7.4: CPU scaling, thermal limits and top USB built in
sudo sh /boot/kswitch.sh k74     # stock 7.4 with the two overlays
sudo sh /boot/kswitch.sh k73     # go back to 7.3.11
sudo reboot
```

The script copies that kernel's `Image`, `uInitrd` and device tree into place and sets `user_overlays=` in
`/boot/armbianEnv.txt` from the `overlays` file in that kernel's folder. It also turns the `a523-u2phy` module loading on or off to match.

**If the board does not come back:** power it off, insert the microSD card, and power it on. It boots from the
card. Then mount the eMMC boot partition and copy the 7.3 files back:

```
sudo mkdir -p /mnt/b
sudo mount /dev/mmcblk2p1 /mnt/b
sudo cp /mnt/b/k73/Image /mnt/b/k73/uInitrd /mnt/b/
sudo cp /mnt/b/k73/dtb/allwinner/sun55i-t527-avaota-a1.dtb /mnt/b/dtb/allwinner/
sudo cp /mnt/b/armbianEnv.txt.bak-pre74 /mnt/b/armbianEnv.txt
sudo umount /mnt/b
```

Power off, remove the card, and power on.

## 4. Results on stock 7.4 (with the cpufreq and usb-top overlays)

| Check | Result |
| --- | --- |
| Kernel | `7.4.0-edge-sunxi64` |
| CPU scaling | 408-1416 MHz (little) and 408-1800 MHz (big). Full speed under load, 408 MHz idle |
| Top USB 3.0 | 5000M, 100 MiB read at 72.0 MB/s, 10 interrupts in 10 s |
| Top USB 2.0 | 480M, 100 MiB read at 31.5 MB/s, 10 interrupts in 10 s |
| Interrupt storm | None |
| Wi-Fi | Hesse Family 5G, 5180 MHz |
| Bluetooth | Adapter on, scan found nearby devices, JBL Clip 3 still paired and trusted. The speaker was off, so audio was not played |
| end1 (corner) | 1000 Mbps, 0% loss |
| end0 (by HDMI) | 100 Mbps at boot and on 3 down/up cycles, 0% loss |
| LCD | `fb_st7789v` framebuffer 240x135 present |
| dmesg | Same known messages as 7.3, plus the harmless bpf line above |

## 5. Patched 7.4 (what the board runs now)

`/boot/k74p` is the same 7.4 kernel rebuilt with our CPU scaling patch (with 95 °C / 100 °C thermal limits)
and the two USB patches. It needs no overlays and no `a523-u2phy` module, so `user_overlays=` is empty.
It shares the drivers and ramdisk with stock 7.4. The files are in `kernel-work\7.4-patched`.

## Notes

- `apt` still thinks 7.3.11 is the installed kernel. A future `apt upgrade` that installs a newer kernel
  package will overwrite `/boot/Image` and `/boot/uInitrd`. The copies in `/boot/k73` and `/boot/k74` stay.
- **Fixed Dec 29, 2026:** the kernel packages are now held and the ramdisk copy step is guarded, so
  `apt upgrade` can no longer replace the custom kernel. See `11-keeping-apt-safe.md`.
- No 7.4 kernel headers are installed on the board, so building new modules for 7.4 has to be done on the PC
  or after installing the headers package.
- To build a newer kernel later with all our fixes reapplied automatically, see
  `12-rebuild-kernel-with-our-patches.md`. Our patches are saved in `patches\`.
