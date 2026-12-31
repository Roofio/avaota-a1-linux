# Keeping apt updates from replacing the custom 7.4 kernel

Done and checked 2026-12-29 on the Avaota-A1 (Armbian trixie, booting the custom 7.4 kernel from `/boot/k74g`).

## Why this was needed

The board runs a **custom** Linux 7.4 kernel that we built ourselves (see `09-upgrade-to-7.4.md`).
But the package manager, `apt`, does not know about it. As far as `apt` knows, the installed kernel is
Armbian's packaged **7.3.11** kernel.

`/boot` on this board is a FAT32 partition. When Armbian installs a kernel package there, its setup script
**copies** the packaged kernel over `/boot/Image`, and the device-tree package replaces `/boot/dtb`.
So the day Armbian publishes a newer kernel package, a normal

```
sudo apt update && sudo apt upgrade
```

could have put the stock kernel back into `/boot/Image` and `/boot/dtb`, and the board would stop booting
our custom 7.4 kernel (with its CPU scaling, USB and GPU fixes).

There was a second, less obvious way: whenever some other package (for example `udev` or the Armbian board
package) rebuilds the boot ramdisk, a small Armbian script copies the new ramdisk over `/boot/uInitrd`.

## What was changed

**1. Four kernel packages are "held".** A held package is never upgraded by `apt upgrade`.
This is the same thing Armbian's own "freeze kernel" option in `armbian-config` does.

| Package | What it is |
| --- | --- |
| `linux-image-edge-sunxi64` | Armbian's packaged kernel (7.3.11). Its setup script overwrites `/boot/Image` |
| `linux-dtb-edge-sunxi64` | Armbian's packaged device trees. Its setup script replaces `/boot/dtb` |
| `linux-headers-edge-sunxi64` | Kernel headers for 7.3.11 (held so they stay matched to the held kernel) |
| `linux-u-boot-avaota-a1-edge` | The bootloader package (held as a precaution) |

Nothing else is held. `armbian-bsp-cli-avaota-a1-edge`, `armbian-firmware` and all normal programs still
update as usual. No packages were removed.

**2. The ramdisk copy step is guarded.** Armbian's script `/etc/initramfs/post-update.d/99-uboot` was set
aside with `dpkg-divert` (saved as `99-uboot.distrib`, unchanged). A replacement with the same name still
builds `/boot/uInitrd-<version>`, but no longer copies it over `/boot/uInitrd`. `/boot/uInitrd` is only
changed by `/boot/kswitch.sh` now. Because of the diversion, a future update of the Armbian board package
will not quietly put the old script back.

`/lib/modules/7.4.0-edge-sunxi64` (the custom kernel's drivers) does not belong to any package, so `apt`
has no reason to remove it.

## Automatic updates

Automatic background installs (`unattended-upgrades`) are **not installed** on this board. The daily
`apt-daily` timers only refresh the package lists and the "updates available" message at login. Even if
automatic installs were turned on later, held packages would still be skipped.

## Normal updates are safe now

`sudo apt update && sudo apt upgrade` is fine. It updates everything except the four held packages.

## How to check

```
apt-mark showhold
```

Should list the four packages above. To see what an upgrade would do without doing it:

```
apt-get -s upgrade
```

(`-s` means "simulate".) On Dec 29 it listed only `armbian-agent-skills` and `armbian-firstrun-gui`,
and no kernel, device-tree or bootloader package.

Check the ramdisk guard:

```
dpkg-divert --list '/etc/initramfs/post-update.d/*'
```

## Checked on Dec 29

- Before and after, these files had identical fingerprints (sha256): `/boot/Image`, `/boot/uInitrd`,
  `/boot/dtb/allwinner/sun55i-t527-avaota-a1.dtb`, `/boot/armbianEnv.txt`, and the saved kernels in
  `/boot/k73`, `/boot/k74`, `/boot/k74p`, `/boot/k74g`. The 7.4 drivers in `/lib/modules` were unchanged too.
- Running the guarded script by hand left `/boot/uInitrd` unchanged.
- No reboot was needed or done. The board kept running 7.4.0-edge-sunxi64.

## How to undo it

Only if you go back to Armbian's stock packaged kernels for good:

```
sudo apt-mark unhold linux-image-edge-sunxi64 linux-dtb-edge-sunxi64 linux-headers-edge-sunxi64 linux-u-boot-avaota-a1-edge
sudo rm /etc/initramfs/post-update.d/99-uboot
sudo dpkg-divert --rename --remove /etc/initramfs/post-update.d/99-uboot
```

After that, `apt upgrade` can install Armbian kernel updates again, and those will replace `/boot/Image`,
`/boot/uInitrd` and `/boot/dtb`.
