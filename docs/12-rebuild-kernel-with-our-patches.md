# Rebuild the kernel with our patches

Written Dec 29, 2026. For beginners: every command is meant to be copied as is.

Our custom kernel has fixes that Armbian does not ship yet: CPU speed scaling with thermal limits,
the top USB port fix, and the GPU clock fix. They are saved as patch files in
`<workspace>\patches\`. This page explains how to build a newer kernel and have those
fixes put back in automatically. The list of patches and what each one does is in `patches\README.md`.

## Words used here

- **WSL**: Ubuntu Linux running inside Windows on the build PC.
- **Build image**: `kernel-work\a1-kbuild.ext4`, a virtual Linux disk that holds the Armbian build tools.
- **Patch**: a small text file that describes a change to the kernel source code.
- **userpatches**: a folder inside Armbian's build tools where you put your own patches. Armbian applies
  them on every build.
- **Boot slot**: a folder such as `/boot/k74g` on the board that holds one kernel. `/boot/kswitch.sh`
  chooses which slot the board boots.

## Before you start

- The board's `apt` kernel packages are **held on purpose** (see `11-keeping-apt-safe.md`). Leave them
  held. New kernels are built here on the PC and copied into a new boot slot, never installed with `apt`.
- Keep the kernel the board runs now (currently `/boot/k74g`) as the fallback. Never overwrite it.

## 1. Open the build environment

In WSL (Ubuntu-24.04), as root:

```
mountpoint -q /srv/a1k || mount -o loop /mnt/f/Hardware/avaota_a1/kernel-work/a1-kbuild.ext4 /srv/a1k
ls /srv/a1k/armbian-build
```

WSL sometimes restarts on its own, and then the build image is no longer mounted. The first line mounts
it again if needed.

## 2. Update Armbian's build tools

```
/srv/a1k/enter.sh bash -c "cd /build && git pull --ff-only && git log -1 --oneline"
```

This downloads Armbian's newest build scripts and patch lists. It does not change the board.

## 3. Check which kernel version "edge" uses now

```
ls /srv/a1k/armbian-build/patch/kernel/archive | grep sunxi
```

- If `sunxi-7.4` is still the newest, continue with step 4.
- If there is a newer one, for example `sunxi-7.5`, copy our patch folder to the new name first:

```
cp -a /mnt/f/Hardware/avaota_a1/patches/kernel/archive/sunxi-7.4 /mnt/f/Hardware/avaota_a1/patches/kernel/archive/sunxi-7.5
```

  and use `sunxi-7.5` in step 4.

## 4. Copy our patches into Armbian's userpatches

```
bash /mnt/f/Hardware/avaota_a1/tools/sync-userpatches.sh
```

(Add the folder name at the end if it is not `sunxi-7.4`, for example `sync-userpatches.sh sunxi-7.5`.)

The script lists the 7 patches in the order they will be applied and checks that each one is identical
to its original in `upstream\`.

## 5. Check which of our patches Armbian has merged

Before building, look for our changes in Armbian's own patches:

```
cd /srv/a1k/armbian-build/patch/kernel/archive/sunxi-7.4
grep -rl "cpu-frequency-scaling\|avaota-a1-enable-cpu" . ; grep -rl "dwc3_phy_index" .
grep -rl "ccu_maskdiv" .
```

Also check the status of armbian/build PR #12193 (the CPU scaling patch) on GitHub.

- If a patch of ours is now part of Armbian, **remove our copy** before building, or the build stops
  with a patch error:
  1. Delete that `zz-avaota-NN-*.patch` file from `patches\kernel\archive\sunxi-7.4\`.
  2. Run `sync-userpatches.sh` again. It removes the copy from userpatches too.
- For PR #12193 that is `zz-avaota-05-1113-arm64-dts-sun55i-t527-avaota-a1-enable-cpu-frequency-scaling.patch`.
  If the merged version is different from ours, compare them first.
- The USB patches (06, 07) are on hold and not submitted. The GPU patches (01-04) are not submitted either.

## 6. Build the kernel

```
/srv/a1k/enter.sh bash /work/build74.sh > /srv/a1k/build-new.log 2>&1
tail -5 /srv/a1k/build-new.log
```

This takes a while. It runs the same build as for 7.4:

```
./compile.sh kernel BOARD=avaota-a1 BRANCH=edge RELEASE=trixie KERNEL_CONFIGURE=no KERNEL_BTF=no PREFER_DOCKER=no SHARE_LOG=no SYNC_CLOCK=no ARTIFACT_IGNORE_CACHE=yes KERNEL_GIT=shallow
```

To only apply the patches without building (quick check, a few minutes):

```
/srv/a1k/enter.sh bash -c "cd /build && ./compile.sh kernel-patches-to-git BOARD=avaota-a1 BRANCH=edge RELEASE=trixie PREFER_DOCKER=no SHARE_LOG=no SYNC_CLOCK=no KERNEL_GIT=shallow"
```

### Check that our patches were applied

```
grep -h "zz-avaota" /srv/a1k/build-new.log
```

Each of our patches should be listed once, and the log should end without "Patching error".
If a patch fails, Armbian stops. Either it was merged upstream (step 5), or Armbian changed the code
around it and the patch needs refreshing.

The new packages are in `/srv/a1k/armbian-build/output/debs`. Copy them to a new folder, for example
`kernel-work\<new version>\`, so they are kept.

## 7. Rebuild the 696 MHz GPU module

The module `gpu696.ko` only loads on the exact kernel it was built for, so rebuild it after every
kernel build:

```
/srv/a1k/enter.sh bash /a1/tools/build-gpu696.sh
```

It prints the kernel release and the module's `vermagic` (the kernel name stamped into the module).
They must match. The result is saved in `patches\gpu696\out\<kernel release>\gpu696.ko`.

## 8. Put the new kernel in a new boot slot on the board

Do this the same way as the 7.4 upgrade (`09-upgrade-to-7.4.md`): unpack the packages on the PC and
copy the files into a **new** slot, for example `/boot/k75g`, with its own modules folder in
`/lib/modules/<new release>/`. Do not use `dpkg -i`, because that replaces the installed kernel.

Keep the current slot (`k74g`) untouched as the fallback.

Give the new slot a name in `tools\kswitch.sh` if you want the usage line to show it. The script itself
accepts any slot name that has the needed files.

## 9. Switch to the new kernel and test

Before switching, turn off the 696 MHz boot service, because the old `gpu696.ko` will not load on a
different kernel:

```
sudo systemctl disable gpu696.timer
sudo rm -f /etc/gpu696.arm
```

Then switch and reboot:

```
sudo sh /boot/kswitch.sh k75g
sudo reboot
```

After the reboot check `uname -r`, then CPU scaling, the top USB port, the GPU speed, Wi-Fi, Bluetooth,
Ethernet and the LCD, as in the earlier tests.

If the board does not come back, boot from the microSD card and copy the `k74g` files back, as
described in `09-upgrade-to-7.4.md`.

## 10. Turn 696 MHz back on for the new kernel

Only after the new kernel works:

1. Copy the rebuilt `gpu696.ko` for the new kernel to `/usr/local/lib/gpu696/gpu696.ko` on the board
   (keep the old one as a backup first).
2. Re-enable it:

```
sudo systemctl enable gpu696.timer
sudo touch /etc/gpu696.arm
sudo reboot
```

If 696 MHz is later made automatic based on the chip's speed grade, follow that newer setup instead.

## Quick checklist

1. Mount the build image.
2. `git pull` in armbian-build.
3. Check the sunxi patch folder name.
4. `sync-userpatches.sh`
5. Drop patches that were merged upstream.
6. Build, and check the log for `zz-avaota`.
7. `build-gpu696.sh`
8. Copy into a new boot slot, keep the old slot.
9. Turn off gpu696, switch, reboot, test.
10. Install the rebuilt gpu696.ko and turn 696 back on.
