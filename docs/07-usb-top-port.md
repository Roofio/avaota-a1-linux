# Turn on the top USB-A port (Avaota-A1, Armbian edge)

Out of the box, Armbian's Avaota-A1 image leaves the **top** USB-A port dead. Only the bottom port works.
With a device tree overlay and one small driver module, the top port now works at both **USB 2.0 (480M)** and
**USB 3.0 (5000M)**, with **no interrupt storm**. No full kernel rebuild is needed.

Verified 2026-12-29 on Armbian 27.2.0-trunk.2 (trixie), kernel `7.3.11-edge-sunxi64`, booting from eMMC.

**Now built into our 7.4 kernel.** The board currently runs a patched 7.4 kernel that needs neither the overlay
nor the module. See "Kernel patch (draft)" at the end. The overlay method below also works on stock 7.4.

## Result

Test device: Micro Center 32GB USB 3.0 stick (`13fe:6300`) in the top port.

| Test | Result |
| --- | --- |
| Plugged in at boot | Detected as `SuperSpeed` (5000M) on the xHCI controller, shows up as `sda` |
| USB 3.0 direct read (500 MiB) | 41.0 MB/s (the stick itself is slow) |
| USB 2.0 mode (USB 3.0 side switched off for the test) | Detected as `high-speed` (480M) |
| USB 2.0 direct read (300 MiB) | 23.1 MB/s |
| Interrupts, stick idle | About 1 per second |
| Interrupts, no device (both sides switched off in software) | 0 in 10 seconds |
| "nobody cared" / interrupt storm | None |
| Bottom port | Still works as before (bus 2, `ehci-platform`) |

`lsusb -t` after boot:

```
/:  Bus 005.Port 001: Dev 001, Class=root_hub, Driver=xhci-hcd/1p, 480M
/:  Bus 006.Port 001: Dev 001, Class=root_hub, Driver=xhci-hcd/1p, 10000M
    |__ Port 001: Dev 002, If 0, Class=Mass Storage, Driver=usb-storage, 5000M
```

## What was wrong

The top port is wired to the chip's USB 3.0 controller (called DWC3). That controller uses two PHYs
(the analog parts that drive the wires):

- a third USB 2.0 PHY for the normal D+/D- wires
- a shared USB 3.0/PCIe "combo" PHY for the fast USB 3.0 wires

Mainline Linux 7.3 does not have this support. Armbian's 7.3 sunxi kernel already carries it, based on
Mikhail Kalashnikov's draft series "[PATCH 0/7] arm64: allwinner: a523: add USB3.0 support" (Aug 2025).
Armbian leaves it switched off on the Avaota-A1. As of Dec 29, 2026 there is no v2 of that series on the
kernel mailing lists.

Just switching Armbian's version on was not enough. The controller started, but the stick was not detected.
The cause is that Armbian (and the draft series) drive the third USB 2.0 PHY with the older `sun4i-usb` driver,
which treats its registers like the other USB ports' registers. They are laid out differently:

1. **No detection.** The vendor (Allwinner BSP) driver sets two bits in the PHY control register at
   `0x04e00010`: `OTGDISABLE` (bit 10) and `VBUSVLDEXT` (bit 5). `sun4i-usb` leaves them off.
   Setting them made the stick appear right away.
2. **Interrupt storm.** `sun4i-usb` writes `0x701` to offset `0x00`. On this PHY that register is a status and
   interrupt-control register, and bit 0 turns on a "D+/D- changed" interrupt that nothing handles.
   Writing `0x701` back while the stick was connected produced about 14,000 interrupts in 0.2 seconds.
   Clearing it stopped them at once.

So the fix is a tiny driver for that one PHY, copied in behavior from the vendor driver. The DWC3 interrupt
itself is fine and should stay on.

Power: per the v1.5 schematic, both USB-A ports take 5V directly from the board's always-on `VBUS` rail.
There is no switch to turn on in software.

## Check first: does your kernel have the support?

```
grep -E "CONFIG_USB_DWC3=|CONFIG_AW_INNO_COMBOPHY=" /boot/config-$(uname -r)
ls /sys/firmware/devicetree/base/__symbols__/ | grep -E "dwc3|combophy"
```

You want both `=y` and both names listed. You also need the matching kernel headers, `gcc`, `make` and `dtc`:

```
sudo apt install linux-headers-edge-sunxi64 gcc make device-tree-compiler
```

## Install

Files: `overlays/avaota-a1-usb-top.dts` and `overlays/a523-u2phy/` (`a523-u2phy.c` and `Makefile`).

1. Copy them to the board, for example into `~/usb2/`.
2. Build and install the driver module:

   ```
   cd ~/usb2/a523-u2phy
   make -C /lib/modules/$(uname -r)/build M=$PWD modules
   sudo mkdir -p /lib/modules/$(uname -r)/extra
   sudo install -m 644 a523-u2phy.ko /lib/modules/$(uname -r)/extra/
   sudo depmod -a
   echo a523-u2phy | sudo tee /etc/modules-load.d/a523-u2phy.conf
   ```

3. Compile and install the overlay:

   ```
   cd ~/usb2
   dtc -q -@ -I dts -O dtb -o avaota-a1-usb-top.dtbo avaota-a1-usb-top.dts
   sudo mkdir -p /boot/overlay-user
   sudo install -m 755 avaota-a1-usb-top.dtbo /boot/overlay-user/
   ```

4. Back up `/boot/armbianEnv.txt` and add the overlay name to `user_overlays=` (space-separated):

   ```
   sudo cp /boot/armbianEnv.txt /boot/armbianEnv.txt.bak-preusb2
   sudo nano /boot/armbianEnv.txt
   ```

   Example: `user_overlays=avaota-a1-cpufreq avaota-a1-usb-top`

5. Reboot.

Do **not** use Armbian's built-in `usb3` overlay (`sun55i-a527-usb3.dtbo`) on the Avaota-A1. It is written for the
Radxa Cubie A5E and refers to parts this board does not have.

## Check that it works

```
lsmod | grep a523_u2phy
lsusb -t
sudo dmesg | grep -E "xhci|nobody"
grep xhci /proc/interrupts
```

You should see two `xhci-hcd` buses and your device under one of them. Run the `/proc/interrupts` command twice,
10 seconds apart, with the device idle. The count should barely move.

## After a kernel update

The module is built for one exact kernel version. After a kernel update, rebuild and reinstall it (step 2).
Until you do, expect the top port to stay off.

The overlay also uses Armbian's clock number 182 for the USB2 clock (unchanged on 7.4). If a future Armbian changes that numbering,
the overlay will need updating.

## Force USB 2.0 speed (optional)

Setting `maximum-speed = "high-speed"` in the overlay does **not** limit the speed in host mode.
To test USB 2.0 with a USB 3.0 device, switch off the USB 3.0 side until the next reboot (replace 6 with your bus number):

```
echo 1 | sudo tee /sys/bus/usb/devices/usb6/6-0:1.0/usb6-port1/disable
```

## Undo

Remove `avaota-a1-usb-top` from `user_overlays=` in `/boot/armbianEnv.txt` (or restore the backup) and reboot.
Optionally also delete `/etc/modules-load.d/a523-u2phy.conf`.

## Next steps

- Try other devices (keyboard, Wi-Fi adapter, a faster USB 3.0 drive) and hot-plugging.
- Send the PHY fix to Armbian and to the author of the upstream series, so it can be built into the kernel.
  A draft kernel patch is ready: see "Kernel patch (draft)" below.

**Hot-plug verified (Dec 29, 2026, 12:09 PM):** unplugging and re-plugging the USB 3.0 stick in the top port while the board was running re-detected it at 5000M (sda), with no `nobody cared` message and a quiet interrupt count (376 to 380 in 5 s).

## Kernel patch (draft)

A proper kernel version of this fix is in `upstream/usb-phy/` (see its `README.md`). One patch fixes
`drivers/phy/allwinner/phy-sun4i-usb.c` for this PHY, and the other enables the USB3 nodes in the Avaota-A1
device tree. Both are rebased onto Armbian's 7.4 sunxi kernel.

Tested 2026-12-29 as a full `7.4.0-edge-sunxi64` kernel, with no `a523-u2phy` module and no overlays:
5000M (66.1 MB/s read) and 480M (31.6 MB/s read), 10 interrupts in 10 s at idle, and no "nobody cared".
With this kernel the top port shows up as USB buses 1 and 2 instead of 5 and 6.

The board now runs this patched kernel (`/boot/k74p`). To go back to the overlay method, run
`sudo sh /boot/kswitch.sh k74` and reboot. That script also turns the module loading back on.
