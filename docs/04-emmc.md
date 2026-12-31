# Avaota-A1: eMMC — check, back up, restore

Verified on David's board, Dec 28, 2026 (Armbian trixie, kernel 7.3.11-edge, booted from microSD).

## What's on the eMMC from the factory
- Device: `/dev/mmcblk2`, 29.1 GiB (31,272,730,624 bytes), name `UEM`, made 03/2024.
- Health: `cat /sys/block/mmcblk2/device/life_time` gives `0x01 0x01` (0–10% of rated life used).
- Contents: Android 13 (security patch 2023-08), A/B slots, 28 partitions (`super` 3.5G, `userdata` 25.1G),
  vendor kernel 5.15.119 built by Yuzuki on Sep 14, 2024.
- See partitions: `lsblk -o NAME,SIZE,FSTYPE,PARTLABEL /dev/mmcblk2`

## Speed (read-only test, `fio --readonly`, direct I/O)
| | eMMC (HS200, 8-bit, 150 MHz) | microSD (3.3V high-speed, 4-bit, 50 MHz) |
|---|---|---|
| Sequential read, 1M blocks | 90.2 MB/s | 19.9 MB/s |
| Random read, 4K blocks | 5,498 IOPS | 1,183 IOPS |

No mmc errors in `dmesg` during the tests. The microSD slot can't use UHS modes on this board (see roadmap item 2c).

## Back up the factory Android (do this before installing Linux to eMMC)
Reading the eMMC never changes it. The whole chip is copied block by block; unused space compresses to almost nothing.

On the board (booted from microSD) the core command is:
```
sudo dd if=/dev/mmcblk2 bs=4M status=progress | zstd -3 -T0 > emmc-backup.img.zst
```
We streamed it straight to the PC instead with `tools/emmc_backup.py` (Python + paramiko over SSH), so it doesn't
need space on the SD card:
```
$env:A1PW='<board password>'
python tools\emmc_backup.py backups\avaota-a1-emmc-android13-factory.img.zst
```
Result: 1,313,724,330 bytes (1.3 GB) compressed, about 15 minutes over Wi-Fi.
Raw image SHA-256 (checked on the board while reading, and again on the PC after decompressing — they match):
`ff5cbb76f26fac99c33e8fc972ceaf159247111e8398498683028703eafa0cc6`

## Restore Android (this ERASES whatever is on the eMMC)
Boot from microSD, copy the `.img.zst` to the board (it fits on the SD card), then:
```
zstd -dc avaota-a1-emmc-android13-factory.img.zst | sudo dd of=/dev/mmcblk2 bs=4M conv=fsync status=progress
```
Double-check the target is `mmcblk2` (eMMC) and not `mmcblk0` (the SD card you're running from).
Not yet tested on this board.

## Install Armbian to the eMMC (clone the running SD system)
Done Dec 28, 2026. This wipes Android, so back it up first (above).
We copied the running SD system instead of using `armbian-install`. Its eMMC mode would replace the separate
FAT32 `/boot` with a single ext4 partition, and it's still marked "review" status. A clone keeps the exact
layout that's known to boot, plus your Wi-Fi, user, SSH and overlays.

Script: `tools/emmc_install.sh`. Run it as root, from the SD-booted system. It refuses to run unless root is on
`mmcblk0p2` and `mmcblk2` is this exact, unmounted eMMC. What it does:
1. Wipes the old Android GPT (start and end of the disk).
2. Writes an MBR table matching the SD: p1 starts at sector 8192 and is 1 GiB (FAT32, type 0xea); p2 is the rest (ext4).
3. Copies U-Boot from the SD (8 KiB up to 4 MiB) to the same place on the eMMC.
4. Formats both partitions, then copies `/` (from a read-only bind mount) and `/boot` with rsync.
5. Puts the eMMC's new UUIDs into its own `/etc/fstab` and `/boot/armbianEnv.txt`.

Result on David's board:
| Partition | Size | Filesystem | UUID |
|---|---|---|---|
| mmcblk2p1 (`/boot`) | 1 GiB | FAT32 `armbi_boot` | BA21-B765 |
| mmcblk2p2 (`/`) | 28.1 GiB | ext4 `armbi_root` | 77091b12-4268-4654-ad2d-0ce0486c9229 |

Checks: `fsck.vfat -n` and `e2fsck -fn` were clean. The bootloader bytes match the SD
(`cmp -i 8192:8192 -n 4186112 /dev/mmcblk0 /dev/mmcblk2`). File counts and sizes match.
The eMMC boot areas (`mmcblk2boot0/1`) were blank and not enabled for boot, so they were left alone.

### Boot from the eMMC
The chip tries the microSD first. To boot from the eMMC:
1. Run `sudo poweroff`, then unplug power.
2. Remove the microSD.
3. Plug power back in. SSH comes up at the same address with the same login.
4. Check with `findmnt -no SOURCE /`. It should say `/dev/mmcblk2p2`.

If it doesn't boot, put the SD back in and power-cycle. You're exactly where you started.
Status: **booted from eMMC successfully on Dec 29, 2026** (SD removed): `/` = `/dev/mmcblk2p2`, `/boot` = `/dev/mmcblk2p1`, Wi-Fi, SSH and CPU scaling (1.8 GHz) all working, no mmc errors. Boot time 10.9 s (systemd-analyze: 3.1 s kernel + 7.7 s userspace).
Note: the SD and eMMC are now separate copies. Changes made on one won't show up on the other.
