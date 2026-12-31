# Avaota-A1: Ethernet ports (end0 and end1)

Tested on Dec 29, 2026 with Armbian (Debian 13, kernel 7.3.11-edge), booting from eMMC.
Router: ASUS RT-AC56R (its LAN ports are gigabit). Cables: Cat 6.

## Which port is which

The Avaota-A1 has two Ethernet jacks side by side. Linux gives them the names `end0` and `end1`.

| Linux name | Where it is on the board | Controller (driver) | Network chip (PHY) |
| --- | --- | --- | --- |
| `end1` | The **corner** port, at the edge of the board | gmac1 / GMAC200 (`dwmac-sun55i`, `4510000.ethernet`) | Realtek RTL8211F (ID `0x001cc916`) |
| `end0` | The port **next to HDMI** | gmac0 (`dwmac-sun8i`, `4500000.ethernet`) | Realtek RTL8211F (ID `0x001cc916`) |

![The corner Ethernet port is end1, which works at 1 Gbps.](images/ethernet-end1.png)

The arrow marks `end1`, the corner port. `end0` is the jack right next to it, closer to the HDMI port.

## How to check the speed

On the board (over SSH or serial):

```
ip -br addr              # which interfaces are up, and their IP addresses
ethtool end0 | grep Speed
ethtool end1 | grep Speed
```

- `Speed: 1000Mb/s` means gigabit (1 Gbps). `Speed: 100Mb/s` means 100 Mbps, which is 10 times slower.
- If `ethtool` is missing, install it with `sudo apt install ethtool`.
- Both ports get an address from the router automatically (DHCP), using Armbian's `/etc/netplan/10-dhcp-all-interfaces.yaml`.
  On our network, `end1` got `192.168.2.147` and `end0` got `192.168.2.57`. Your addresses may be different.

To see what the other end of the cable (the router) offers:

```
sudo ethtool end0 | grep -A3 "Link partner advertised"
```

## Results on this board

| Port | Result |
| --- | --- |
| `end1` (corner) | **Works at 1 Gbps**, full duplex, 0% packet loss |
| `end0` (next to HDMI) | **Works at 100 Mbps only** on this board. At 100 Mbps it is clean: 0% loss |

### What happened with end0

1. **First test, stock settings.** end0 linked at 1000 Mbps, but most pings were lost, and the loss got worse
   with bigger packets: 15% (56 bytes), 75% (500 bytes), 90% (1000 bytes), 95% (1400 bytes).
   The board counted 0 receive CRC errors (damaged packets), which points to the link itself being unstable.
2. **Timing overlay.** Gigabit over the chip-to-PHY connection (RGMII) depends on small timing delays.
   The stock device tree uses `tx-delay-ps = 100` and `rx-delay-ps = 300` for end0. We tried an overlay,
   `avaota-a1-gmac0-delay` (`tx-delay-ps = 0`, `rx-delay-ps = 300`). After that, end0 linked only at 100 Mbps.
3. **Cable swap.** We swapped the two Cat 6 cables between the board's ports. `end1` still linked at 1 Gbps and
   `end0` still dropped to 100 Mbps. So the cables and the router ports are ruled out.
4. **Back to stock, then reboot.** The overlay was removed (`user_overlays=avaota-a1-cpufreq` in
   `/boot/armbianEnv.txt`; backup `/boot/armbianEnv.txt.bak-pregmac0`). end0 still came up at 100 Mbps, full duplex.
   It linked about 13 seconds after boot, while end1 linked at 1 Gbps after about 4 seconds. That extra time is
   typical of a port that tries gigabit, fails, and falls back to 100 Mbps.
   `sudo ethtool end0` showed that end0 still offers gigabit, but the router only offers 10/100 back to it.
5. **At 100 Mbps**, 20 pings at 1400 bytes and 20 pings at 56 bytes had 0% loss.

The overlay is **not** in use. Its source is still on the board at `~/ethfix/avaota-a1-gmac0-delay.dts`, for reference only.

### Likely cause

Most likely a **hardware fault on this board**, on the end0 side: the jack, the magnetics (the small transformer
inside or behind the jack), or the PHY chip. This is likely, but not proven.

Why we think so: 100 Mbps Ethernet (100BASE-TX) uses only **2 of the 4 wire pairs** in the cable.
Gigabit (1000BASE-T) needs **all 4 pairs**. If one of the two extra pairs on the end0 side is bad, the port can
still work at 100 Mbps but cannot hold a gigabit link. That also explains the heavy packet loss when end0
briefly held a gigabit link.

It does not look like a mainline driver bug: the same driver family runs `end1` at 1 Gbps without problems,
and changing the timing delays did not help.

### Confirming test: gigabit only

Force end0 to offer gigabit only:

```
sudo ethtool -s end0 autoneg on advertise 0x020
```

This was run on Dec 29, 2026 at 10:11 AM ET. end0 lost its link straight away and was still down
(`Link detected: no`) more than a minute later, while set to offer only 1000baseT/Full.
That supports the hardware explanation: when end0 is not allowed to fall back to 100 Mbps, it does not link at all.

To go back to normal afterwards, allow all speeds again:

```
sudo ethtool -s end0 autoneg on advertise 0x02f
```

(or just reboot). Testing a second Avaota-A1 would show whether this affects only this unit.

## Troubleshooting steps we used

These are handy for any "slow Ethernet" problem.

**1. Check the link speed** (see above).

**2. Ping with different packet sizes, through one specific port.**
`-I` picks the interface the ping goes out of, and `-s` sets the packet size:

```
ping -I end0 -s 56 -c 20 192.168.2.1
ping -I end0 -s 1400 -c 20 192.168.2.1
```

Replace `192.168.2.1` with your router's address. Look at the "packet loss" percentage at the end.
Loss that grows with packet size points to a bad link.

To see receive errors counted by the port:

```
ip -s link show end0
```

**3. Swap the cables.** Move the cable from the good port to the suspect port, and the other way round.
If the problem follows the cable, the cable or router port is at fault. If it stays with the same board port, the board is at fault.

**4. Check what the router offers** with `sudo ethtool end0` ("Link partner advertised link modes").
If the router lists only 10/100 for a gigabit port, it usually means gigabit was tried and failed.

**5. See how long the link takes** after boot:

```
journalctl -b -k | grep "Link is Up"
```

## Several network connections at once (ARP setting)

The board can be on Wi-Fi and both Ethernet ports at the same time, all on the same home network.
With several connections on one network, Linux may answer an ARP request (the "who has this IP address?" question)
on the wrong interface. This is called "ARP flux" and can confuse other devices.

The usual fix is a small settings file, `/etc/sysctl.d/90-multihome-arp.conf`, containing:

```
net.ipv4.conf.all.arp_ignore = 1
net.ipv4.conf.all.arp_announce = 2
```

**Note (Dec 29, 2026):** this file was first saved empty by mistake. It was rewritten with both settings and they were applied
right away (`arp_ignore=1`, `arp_announce=2`), so the fix is active now and survives reboots.
To check: `ls -l /etc/sysctl.d/90-multihome-arp.conf` and `sysctl net.ipv4.conf.all.arp_ignore net.ipv4.conf.all.arp_announce`.

## Throughput: why end1 measured only ~100 Mbit/s (Dec 29, 2026)

**Symptom.** end1 linked at 1 Gbps, but iperf3 against the Windows PC (the test PC, Realtek 2.5GbE at 1 Gbps) gave only
about 110-125 Mbit/s when the board received and 63-90 Mbit/s when it sent.

**Cause: the slowdown is on the PC's side of the path, not on the board.** Evidence:

| Test | Result | What it shows |
| --- | --- | --- |
| Board sending UDP to the PC with flow control off | Board sent 506 Mbit/s, PC got 84 Mbit/s | end1 can transmit fast. Something between the router and the PC is dropping the rest. |
| Same test with flow control on (normal) | Router sent end1 thousands of **pause frames** | The router is telling the board to slow down because the PC side can't keep up. |
| PC sending UDP to the **router** (not the board) | About 134-142 Mbit/s at most | The PC can't send faster than this even without the board involved. |
| end0 against the PC (end0 had linked at 1 Gbps) | 104 Mbit/s receive, 68 Mbit/s send | A different Ethernet controller on the board hit the same limit. |
| **Board to board through the router** (end1 <-> end0) | **766-921 Mbit/s** both ways (TCP), 895 Mbit/s (UDP) | end1 and the router handle near-gigabit. |
| Ping from the board: router 0.6 ms, PC 2.3 ms. From the PC: router 1-2 ms with spikes to 75 ms | | Extra delay on the PC's link. |

**Ruled out on the board:**
- **Asymmetric routing (replies leaving through the 100 Mbps end0).** The byte counters showed all test traffic on end1.
  With end0 shut down, results didn't change (113 Mbit/s receive, 70 Mbit/s send).
- **Offloads, ring buffers, and interrupt placement.** Turning off checksum/GSO/GRO offloads made things slower.
  Doubling the ring buffers to 1024 and moving the end1 interrupt to CPU4 had little effect on the PC test
  (125 Mbit/s receive, 83 Mbit/s send). TSO is fixed off in this driver.
- **CPU.** During PC tests CPU0 was only 30-45% busy, and the other cores were idle.
- **Errors.** The board counted 0 CRC errors and 0 receive drops on end1.

**Still to check on the PC side (needs David):** what sits between the PC and the router (a wall jack, another switch,
a powerline or mesh adapter?), the cable, and the router port. Also worth trying: the PC on a different router port or cable,
or a test from a second wired computer. The PC's Realtek driver is from Oct 2021 (`rt640x64.sys`), and its
"Green Ethernet", "Power Saving Mode" and "Gigabit Lite" settings are on. Nothing on the PC was changed.

### Board-to-board test (no PC needed)

You can test the board's own Ethernet speed by sending traffic out one port and back in the other, through the router.
This needs both ports connected. It uses a temporary network namespace with a macvlan on end0 and the spare address 192.168.2.250:

```
sudo ip netns add ethtest
sudo ip link add ethmac link end0 type macvlan mode bridge
sudo ip link set ethmac netns ethtest
sudo ip -n ethtest addr add 192.168.2.250/24 dev ethmac
sudo ip -n ethtest link set ethmac up
sudo ip netns exec ethtest iperf3 -s -1 -D -p 5203
iperf3 -c 192.168.2.250 -B 192.168.2.147%end1 -p 5203 -t 6        # end1 sends (add -R: end1 receives)
sudo ip netns del ethtest                                          # clean up
```

One board handles both ends, so the CPU becomes the limit. By default both Ethernet interrupts run on CPU0,
which then sits at 100% (softirq) and results swing between 70 and 270 Mbit/s. To spread the load, temporarily
move the interrupts to other cores. Check the numbers with `grep end /proc/interrupts`; on this board, end1 is 477 and end0 is 487:

```
sudo sh -c 'echo 4 > /proc/irq/477/smp_affinity_list; echo 5 > /proc/irq/487/smp_affinity_list'
# ...test...
sudo sh -c 'echo 0-7 > /proc/irq/477/smp_affinity_list; echo 0-7 > /proc/irq/487/smp_affinity_list'
```

The onboard LCD's SPI interrupt (`sun6i-spi`, about 1,800 per second) also runs on CPU0.

### Route preference fix (applied, permanent)

end0 and end1 are on the same network. Both had route metric 100, so Linux could pick either one for local traffic.
After end0 relinked during testing, `ip route get 192.168.2.116` really did switch to end0.
A new netplan file, `/etc/netplan/05-end0-metric.yaml`, gives end0 metric 200, so end1 is always preferred:

```
network:
  version: 2
  renderer: networkd
  ethernets:
    a-end0:
      match:
        name: "end0"
      dhcp4: yes
      dhcp6: yes
      ipv6-privacy: yes
      dhcp4-overrides:
        route-metric: 200
      dhcp6-overrides:
        route-metric: 200
```

It was applied with `sudo netplan generate`, `sudo networkctl reload` and `sudo networkctl reconfigure end0`, with no loss of
connectivity. The routes are now end1 metric 100, end0 metric 200, and wlan0 metric 600.
To undo: `sudo rm /etc/netplan/05-end0-metric.yaml && sudo netplan apply`.
This makes the routing predictable, but it doesn't change the PC throughput, because the bottleneck is elsewhere.

### Surprise: end0 linked at 1 Gbps

After the netplan reload at 12:33 PM ET on Dec 29, end0 came up at **1 Gbps** (`Link is Up - 1Gbps/Full`), and the router
now offered it 1000baseT. At gigabit, end0 had 0% loss on 30 pings of 1400 bytes and carried 766-921 Mbit/s in the board-to-board test.
It counted 0 errors, but some receive drops while the CPU was saturated. So end0's gigabit problem may be intermittent
rather than a permanent hardware fault. It needs re-checking after the next reboot (`sudo ethtool end0 | grep Speed`).

## Recommendation

- Use the **corner port (`end1`)** for gigabit.
- `end0` (next to HDMI) usually links at **100 Mbps** on this board (it linked at 1 Gbps once on Dec 29, see above). Fine for SSH or light use.
- If a PC test shows only ~100 Mbit/s, run the board-to-board test above before blaming the board.

## Checking end0 with a multimeter

Power off and unplug both cables. Set the meter to its lowest ohms range. On the underside of the end0 jack (next to HDMI), the square pad is P1 and the pins zigzag between two rows. Measure across each pair: P5 to P6 and P8 to P9 are the gigabit-only pairs (the suspects); P2 to P3 and P4 to P7 are the 100 Mbps pairs. Each pair goes through a transformer coil in the jack and should read about 1-2 ohms. Measure the same positions on the end1 jack to compare: a pair that reads open (OL) or much higher than end1 points to a bad coil or cracked joint. Pin map from schematic v1.5 sheet 11 (RJ1).

![Multimeter points on the end0 jack](images/multimeter-end0.png)


### Multimeter results (Dec 29, 2026)

On both jacks, all four pairs on the underside pins (P2-P3, P4-P7, P5-P6, P8-P9) read **0.7 ohm** on the 20 ohm range. So the end0 jack's solder joints and its chip-side transformer coils are fine. The socket's cable-side contacts (pins 4-5, 7-8) were not measured. The remaining suspects are the traces between the jack and the RTL8211F (U12), or the PHY chip itself. Neither is a practical home repair.

**Decision:** use the corner port (end1) for gigabit. end0 stays as a 100 Mbps second port.

## Help wanted: does your end0 do gigabit?

We only have one Avaota-A1, so we can't tell if this is a one-off fault or affects other boards. If you have an Avaota-A1, plug a gigabit cable into the port **next to HDMI** and run:

```
sudo ethtool end0 | grep -E 'Speed|Link partner advertised link modes' -A2
```

Please post your result (board revision, OS and kernel, and the Speed line) on the Pine64 forum or as an issue. If yours links at 1000Mb/s with no packet loss (`ping -c 50 -s 1400 -I end0 <router-ip>`), this board's fault is a one-off.

### Draft forum post (not posted yet)

> **Avaota-A1: end0 (port by HDMI) won't hold gigabit, falls back to 100 Mbps. Can anyone check theirs?**
> Board: Avaota-A1 4GB/32GB, PCB v1.5, Armbian trixie, kernel 7.3.11-edge-sunxi64. The corner port (end1, GMAC200) links at 1 Gbps with 0% loss. The port next to HDMI (end0, gmac0, RTL8211F) first linked at 1 Gbps with heavy packet loss (15-95%, worse with bigger packets). It now always negotiates 100 Mbps after about 13 s, and with gigabit-only advertised it won't link at all. Cable and router port are ruled out by swapping, and stock DT delays were restored. A multimeter shows all four transformer pairs on the jack's underside at 0.7 ohm on both jacks. At 100 Mbps it's clean. Does your end0 link at 1000 Mbps? Output of `ethtool end0` would help.


### Update 2026-12-29: cause of the ~100 Mbit/s PC results

The test PC (the test PC) reaches the router through a **powerline adapter** (Ethernet over the house wiring). Powerline links typically deliver about 100-150 Mbit/s in practice and add latency spikes, which matches what we measured (PC to router max ~140 Mbit/s, pings up to 75 ms). The Avaota-A1's Ethernet is not the bottleneck: board-to-board through the router reached 766-921 Mbit/s.

**Tip for testers:** when benchmarking Ethernet, make sure the other machine is wired directly to the same router or switch, not through powerline, mesh or Wi-Fi bridges.

### Recheck on kernel 7.4 (Dec 29, 2026, 1:55 PM)

After rebooting into `7.4.0-edge-sunxi64`, end0 came up at **100 Mbps** again. Three `ip link set end0 down` /
`up` cycles each relinked at 100 Mbps (after 14, 14 and 18 s), with 0% loss. end1 stayed at 1000 Mbps with 0% loss.
So the 1 Gbps seen at 12:33 PM did not last. The fault is intermittent, and the help-wanted flag stays.

On the next two 7.4 reboots end0 came up at 1000 Mbps (0% loss on 30 pings) and then at 100 Mbps again.
