# Quick-Start Guide

Get the Yuzuki Avaota-A1 running Armbian (`sunxi64` edge, Debian 13 trixie) cleanly in a few minutes.

## 1. Flash Armbian to microSD

1. Download the latest **Armbian edge (`sunxi64`)** image for `avaota-a1` (kernel 7.4+).
   - **Note:** CPU frequency scaling and USB 3.0 host support are merged in `armbian/build` (`sunxi-7.4`) and included automatically in newer builds.
2. Flash to a microSD card using Raspberry Pi Imager, Balena Etcher, or `dd`.
3. Insert the card, plug in Ethernet (`end1` is the corner port), and connect 12 V power (5.5 x 2.1 mm, center-positive).

## 2. First Boot & Login

- **Over SSH:** Find the board on your LAN (`avaota-a1.local` or your router's DHCP table) and connect:
  ```bash
  ssh root@avaota-a1.local
  ```
  Default initial password is `1234`. Armbian's first-run wizard will prompt you to set a new root password, create a regular user, and configure locale/Wi-Fi.
- **Over Serial Console (optional):** 115200 baud, 8N1, 3.3 V logic on the 40-pin header (`PB9` = TX, `PB10` = RX, GND).

## 3. Install to Onboard 32 GB eMMC

Once booted from microSD and happy with the image, copy it to the faster onboard eMMC:

```bash
sudo armbian-install
```

Choose **"Boot from eMMC - system on eMMC"**. When finished, power off, remove the microSD card, and power back on.

> **Recovery tip:** Keep your working microSD card handy. If a kernel or DTB tweak ever breaks eMMC boot, inserting the microSD card boots from SD first so you can mount `/dev/mmcblk2p1` and restore `/boot`.

## 4. Verify Hardware After Boot

Check kernel version, CPU scaling, GPU driver, and temperatures:

```bash
uname -a
cat /sys/devices/system/cpu/cpufreq/policy0/scaling_available_frequencies
cat /sys/devices/system/cpu/cpufreq/policy4/scaling_available_frequencies
dmesg | grep -i panfrost
for z in /sys/class/thermal/thermal_zone*; do
  echo "$(cat $z/type): $(( $(cat $z/temp) / 1000 )) C"
done
```

Check your chip's factory speed grade (read-only):

```bash
sudo sh speedbin/avaota-speedbin.sh
```

## 5. Cooling & Performance Tips

- **Add a heatsink** if running sustained all-core CPU or GPU loads. Without a heatsink, idle sits near ~58–60 °C and all-core loads hit thermal throttling (~95 °C CPU / 90 °C GPU).
- **Use 5 GHz Wi-Fi** if you use Bluetooth audio—the AIC8800 shares a single antenna, so Bluetooth audio heavily disrupts 2.4 GHz Wi-Fi.
- **Gigabit Ethernet tuning:** Moving Ethernet IRQs off `CPU0` onto a big core (`CPU4`/`CPU5`) boosts `iperf3` throughput from ~200 Mbps to ~850–920 Mbps.
