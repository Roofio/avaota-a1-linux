# Avaota-A1: Benchmarks compared with Raspberry Pi 4 and Pi 5

Measured on Dec 29, 2026 on a Pine64 Yuzuki Avaota-A1 (4GB RAM / 32GB eMMC, Allwinner A527/T527,
8x Cortex-A55). Armbian Debian 13 (trixie), kernel 7.3.11-edge-sunxi64, booting from eMMC.
CPU frequency scaling on (overlay from `03-cpu-frequency-scaling.md`), governor `ondemand`.
No heatsink or fan was fitted.

The Raspberry Pi numbers are **published results from other people**, not measured here. Sources are linked
in each section. Test conditions differ (see "Things that make the comparison imperfect").

## Summary

| Test (higher is better) | Avaota-A1 | Raspberry Pi 4 | Raspberry Pi 5 | Source for Pi numbers |
| --- | --- | --- | --- | --- |
| 7-Zip, all cores (MIPS) | **8,328** | 5,640 | 11,830 | sbc-bench |
| 7-Zip, 1 thread (MIPS) | **1,906** | 1,752 | 3,305 | sbc-bench |
| sysbench CPU, 1 thread (events/s) | **810.5** | 1,477.8 | 2,737.5 | leoncode.co.uk |
| sysbench CPU, all cores (events/s) | **5,887** (8 threads) | 5,901 (4 threads) | 10,945 (4 threads) | leoncode.co.uk |
| sysbench CPU, 4 threads (events/s) | 3,375 | 5,901 | 10,945 | leoncode.co.uk |
| Memory copy, tinymembench memcpy (MB/s) | **2,848** | 2,578 | 6,025 | sbc-bench |
| Memory fill, tinymembench memset (MB/s) | **4,161** | 3,115 | 9,985 | sbc-bench |
| OpenSSL AES-256-CBC, 16K blocks, 1 thread (1000 bytes/s) | **837,563** | 36,258 | 1,368,097 | sbc-bench |
| Ethernet iperf3, receive (Mbit/s) | 855 (see note) | 941 | 941 | sbc.compare |
| Ethernet iperf3, send (Mbit/s) | 766-921 (see note) | 942 | 937 | sbc.compare |
| Storage, sequential read (MB/s) | **85.9** (eMMC) | 45.2 (microSD) | 87.5 (microSD) | sbc.compare |
| Storage, sequential write (MB/s) | **88.5** (eMMC) | 38.6 (microSD) | 70.1 (microSD) | sbc.compare |
| Storage, random 4K read (IOPS) | **~5,325** (eMMC) | 4,188 (microSD) | 5,643 (microSD) | sbc.compare |

In short: with all 8 cores busy, the Avaota-A1 lands **between the Pi 4 and the Pi 5** in 7-Zip
(about 1.5x a Pi 4, about 70% of a Pi 5). One Cortex-A55 core is slower than one Pi 4 core in sysbench,
but a bit faster in 7-Zip. Memory speed is a little above the Pi 4 and about half the Pi 5.
The onboard eMMC is about as fast as the Pi 5's microSD for reading and faster for writing.
The corner Ethernet port can carry close to gigabit. The low numbers first measured against the Windows PC came from the PC side of that path: see the network section.

## What each test means

- **7-Zip (`7z b`)** compresses and decompresses data and gives a score in MIPS (millions of instructions
  per second, compared against a reference PC). It is the most common "one number" CPU comparison for small boards.
  It uses memory too, so it is not a pure CPU test.
- **sysbench CPU** counts how many times per second the CPU can find all prime numbers up to 10,000.
  It is almost pure CPU work and scales with clock speed.
- **OpenSSL speed** measures encryption and hashing speed. The A55 cores have the ARMv8 crypto instructions
  (`aes`, `sha2` in `/proc/cpuinfo`), and so does the Pi 5. The Pi 4 does not, which is why its AES number is so low.
- **tinymembench / mbw** measure how fast the CPU can copy (`memcpy`) or fill (`memset`) memory.
- **fio** measures storage speed: sequential (large 1 MB blocks, like copying a big file) and random 4K
  (many tiny reads/writes, like an operating system or database). IOPS = input/output operations per second.
- **iperf3** measures network throughput between two computers.

## CPU

### 7-Zip 25.01

| Run | Compressing (MIPS) | Decompressing (MIPS) | Total rating (MIPS) |
| --- | --- | --- | --- |
| All 8 threads (`7z b`) | 5,326 | 11,330 | **8,328** |
| 1 thread (`7z b -mmt1`) | 1,269 | 2,543 | **1,906** |

During the all-core run the board got hot and slowed itself down (see "Temperatures and clocks").
The 1-thread run measured about 1,790 MHz, so it ran on a big core (the big cores go up to 1800 MHz).

Pi comparison, from Thomas Kaiser's sbc-bench results table
(https://github.com/ThomasKaiser/sbc-bench/blob/master/Results.md), 64-bit systems:

| Board | 7-Zip multi | 7-Zip single | Details |
| --- | --- | --- | --- |
| Raspberry Pi 4 B, 1800 MHz | 5,640 | 1,752 | Armbian Jammy arm64, kernel 5.15 ([log](https://github.com/ThomasKaiser/sbc-bench/blob/master/results/3InF.txt)) |
| Raspberry Pi 4 B, 1800 MHz | 5,790 | 1,769 | Raspberry Pi OS Bullseye arm64 ([log](https://github.com/ThomasKaiser/sbc-bench/blob/master/results/3OBF.txt)) |
| Raspberry Pi 5 B, 2400 MHz | 11,830 | 3,305 | Bookworm arm64, kernel 6.6 ([log](https://github.com/ThomasKaiser/sbc-bench/blob/master/results/8-NK.txt)) |
| Raspberry Pi 5 B, 2400 MHz | 11,010 | 3,196 | Bookworm arm64, kernel 6.1 |

Another source, sbc.compare (https://sbc.compare/raspberry-pi-5/raspberry-pi-4), gives "combined" 7-Zip scores of
Pi 4: 5,192 multi / 1,541 single, and Pi 5: 12,000 multi / 3,334 single. That Pi 4 was a 2GB model and the Pi 5 an 8GB model,
both with the `performance` governor.

Note: sbc-bench uses 7-Zip 16.02; we used 7-Zip 25.01. Scores from different 7-Zip versions are close but not identical.

### sysbench CPU (sysbench 1.0.20, 60 seconds, primes up to 10,000)

| Threads | Avaota-A1 (events/s) |
| --- | --- |
| 1 | 810.52 |
| 4 | 3,374.65 |
| 8 | 5,887.07 |

Earlier runs on this board (shorter tests) gave 710.35 (1 thread) and 5,967.74 (8 threads).

Pi comparison, from https://leoncode.co.uk/articles/raspberry-pi-benchmarks/ (sysbench 1.0.20, same commands, 60 s):

| Board | 1 core | 4 cores |
| --- | --- | --- |
| Raspberry Pi 4 | 1,477.83 | 5,900.85 |
| Raspberry Pi 5 | 2,737.49 | 10,945.45 |

So all 8 Avaota cores together do about the same sysbench work as the Pi 4's 4 cores.

### OpenSSL 3.5.10 speed (`-elapsed`, 5 s per block size)

Numbers are in 1000s of bytes per second.

| Test | 16 B | 64 B | 256 B | 1024 B | 8192 B | 16384 B |
| --- | --- | --- | --- | --- | --- | --- |
| AES-256-CBC, 1 thread | 133,019 | 371,247 | 638,918 | 779,427 | 833,711 | 837,563 |
| SHA-256, 1 thread | 7,003 | 34,439 | 156,568 | 330,921 | 710,489 | 706,042 |
| AES-256-CBC, 8 threads | 785,291 | 2,105,870 | 3,635,193 | 4,457,603 | 4,643,884 | 4,728,609 |
| SHA-256, 8 threads | 85,066 | 302,311 | 970,564 | 2,239,763 | 4,079,138 | 4,300,325 |

sbc-bench's "AES" column is the AES-256-CBC 16384-byte result: Pi 4 (Armbian arm64) 36,258; Pi 5 1,368,097.
The Pi 4's BCM2711 has no ARMv8 crypto instructions, so it is much slower at AES.

## Temperatures and clocks

Sampled every 2 seconds during the runs. `cpu0` = little-core cluster sensor, `cpu4` = big-core cluster sensor.
The kernel starts slowing the CPU at 70 °C and again at 90 °C (passive trip points); 110 °C is the critical point.

| Phase | Peak cpu0 / cpu4 | Clocks seen |
| --- | --- | --- |
| Start (just before tests) | 59 / 60 °C | |
| 7-Zip, all cores | 98 / 99 °C | Throttled: little cores down to 1320 MHz (max 1416), big cores down to 1584-1680 MHz (max 1800) |
| 7-Zip, 1 thread | 81 / 82 °C | Big core about 1790 MHz |
| sysbench, 8 threads | 89 / 90 °C | Big cores briefly 1680 MHz |
| OpenSSL, 8 threads | **105 / 106 °C** | Throttled: little cores 1104 MHz, big cores 1584 MHz |
| fio disk tests | 73 / 72 °C | |

The board stayed below the 110 °C critical point, but all-core loads clearly run into thermal throttling
without cooling. A heatsink or fan would probably raise the all-core scores. Worth testing later.

## Memory

| Test | Result |
| --- | --- |
| tinymembench standard memcpy | 2,848.1 MB/s |
| tinymembench standard memset | 4,160.5 MB/s |
| tinymembench "C copy" | 2,949.9 MB/s |
| mbw memcpy, 256 MiB, average of 5 | 2,850 MiB/s |
| sysbench memory, 1M blocks, 1 thread, write | 3,534 MiB/s |
| tinymembench random read latency, 64 MiB block | 140.2 ns |

tinymembench counts 1 MB = 1,000,000 bytes.

Pi comparison (sbc-bench, tinymembench):
Pi 4 (Armbian arm64): memcpy 2,578 MB/s, memset 3,115 MB/s.
Pi 5 (Bookworm arm64, kernel 6.6): memcpy 6,025 MB/s, memset 9,985 MB/s.
(The other Pi 5 entry, kernel 6.1, shows memcpy 5,270 and memset 14,060.)

## Storage (eMMC, fio on a 1 GB test file in the home folder, direct I/O)

| Test | Result |
| --- | --- |
| Sequential read, 1M blocks | 82.0 MiB/s (85.9 MB/s) |
| Sequential write, 1M blocks | 84.4 MiB/s (88.5 MB/s) |
| Random read, 4K blocks | 20.8 MiB/s (21.8 MB/s), about 5,325 IOPS |
| Random write, 4K blocks | 31.1 MiB/s (32.6 MB/s), about 7,960 IOPS |

The eMMC runs in HS200 mode, 8-bit, 150 MHz. An earlier read-only test of the raw device gave 90.2 MB/s sequential
read and 5,498 IOPS random read (`04-emmc.md`), close to these file-based results. The test file was deleted afterwards.

Pi comparison (sbc.compare, fio on the Raspberry Pi 64GB microSD card, https://sbc.compare/raspberry-pi-5/raspberry-pi-4):

| Test | Pi 4 microSD | Pi 5 microSD |
| --- | --- | --- |
| Sequential read 1M | 45.2 MB/s | 87.5 MB/s |
| Sequential write 1M | 38.6 MB/s | 70.1 MB/s |
| Random read 4K | 16.3 MB/s (4,188 IOPS) | 22.0 MB/s (5,643 IOPS) |
| Random write 4K | 12.6 MB/s (3,226 IOPS) | 15.1 MB/s (3,866 IOPS) |

These are **different kinds of storage** (soldered eMMC vs a microSD card), so this compares the usual boot
storage of each board, not the controllers alone. A Pi with an NVMe SSD is much faster (sbc.compare measured
about 885 MB/s sequential read on a Pi 5 with a Crucial P5 Plus).

## Network (iperf3)

Setup: iperf3 server on the board, client on the Windows PC the test PC (wired Ethernet, 1 Gbps link).
Running the server on the PC did not work: Windows Firewall has inbound **block** rules named "iperf3"
(Private profile), so the board's connection timed out. Firewall settings were not changed; the reverse direction
(server on the board) works because the PC makes an outgoing connection.
Windows iperf3 3.22.2 from https://github.com/ar51an/iperf3-win-builds (release 3.22.2), in `tools\iperf3\`.
Board iperf3 3.18.

The board has three network connections on the same subnet, and Linux may send replies through a different port
than the one that received the data. Each server was therefore bound to one port with `iperf3 -s -B <ip>%<device>`,
and the interface byte counters were checked to confirm which port carried the data.

### Corner Ethernet port (end1), link 1000 Mb/s full duplex on both ends

| Direction | Run 1 (10 s) | Run 2 (20 s) | Run 3 (10 s) |
| --- | --- | --- | --- |
| PC -> board (board receives) | 116 Mbit/s | 118 Mbit/s | 105 Mbit/s |
| Board -> PC (board sends) | 88 Mbit/s, 0 retr | 68 Mbit/s, 118 retr | 73 Mbit/s, 32 retr |

4 parallel streams: 123 Mbit/s receive, 72 Mbit/s send. UDP from the PC at a requested 900 Mbit/s arrived at
116 Mbit/s (0.11% loss). A plain TCP copy from the PC (no iperf) reached 128 Mbit/s.

**The numbers in the table above are limited by the PC side of the path, not by end1.**
A follow-up investigation on Dec 29, 2026 found:

- When end1 sent UDP toward the PC with flow control turned off, the board put out 506 Mbit/s, but only 84 Mbit/s
  reached the PC. With flow control on, the router sent end1 thousands of pause frames telling it to slow down.
- The PC could only send about 110-145 Mbit/s of UDP, even to the router itself.
- end0, when it happened to link at 1 Gbps, showed the same limit against the PC (104 Mbit/s receive, 68 Mbit/s send).

To measure the board without the PC, traffic was sent from one of the board's Ethernet ports, through the router,
and back into the other port:

| Direction (board port to board port, through the router) | Result |
| --- | --- |
| end0 -> end1 (end1 receives), TCP | 855-862 Mbit/s |
| end1 -> end0 (end1 sends), TCP | 766-921 Mbit/s |
| end0 -> end1 (end1 receives), UDP | 895 Mbit/s |

These results needed both Ethernet interrupts moved off CPU0 onto CPU4-5. With the default placement on CPU0,
the same test only reached about 70-270 Mbit/s, because CPU0 was 100% busy handling network traffic.
Moving the interrupt did not fix the PC test (125 Mbit/s receive, 83 Mbit/s send).
The summary table uses these board-to-board results. They are a lower bound, since one board handled both ends.
Details are in `06-ethernet.md`.

Pi comparison: Pi 4 and Pi 5 both reach about 930-940 Mbit/s on iperf3 over Ethernet
(sbc.compare: Pi 4 942 up / 941 down, Pi 5 937 up / 941 down; Tom's Hardware: Pi 5 933/932, Pi 4 939/938,
https://www.tomshardware.com/news/raspberry-pi-5-wi-fi-faster; Pi 4 933 Mbit/s at https://pidramble.com/wiki/benchmarks/networking).

### Wi-Fi, 5 GHz "Hesse Family 5G" (5180 MHz, signal about -32 dBm, link up to 390 Mbit/s)

The PC's own Wi-Fi was disconnected, so this path is board Wi-Fi -> router -> PC wired Ethernet.

| Direction | 10 s run | 20 s run |
| --- | --- | --- |
| PC -> board (board receives) | 68.5, then 48.9 Mbit/s | 48.6 Mbit/s |
| Board -> PC (board sends) | 80.8 Mbit/s | 79.0 Mbit/s |

Pi comparison, 5 GHz iperf3 near the router (Tom's Hardware, link above): Pi 4 about 64 Mbit/s,
Pi 5 about 217 Mbit/s. Wi-Fi results depend heavily on the router, distance and interference, so treat this as a rough guide.
Also note the PC side of this path was itself limited to roughly 70-120 Mbit/s, so these Wi-Fi numbers may be held back by it.

## Things that make the comparison imperfect

- Pi numbers come from other people's tests, with different OS versions, kernels, 7-Zip versions and cooling.
- The Avaota-A1 ran the `ondemand` governor and throttled under all-core load. sbc.compare used `performance`.
- The Pi 4 originally ran at 1.5 GHz; later revisions run at 1.8 GHz by default. The sbc-bench Pi 4 rows used here are 1800 MHz.
- Storage compares eMMC with microSD cards.
- Network: the Avaota Ethernet figures come from a board-to-board test through the router, with interrupts moved off CPU0; see above.

## How to repeat these tests

On the board:

```
sudo apt install 7zip sysbench tinymembench mbw fio iperf3 iw ethtool

7z b                 # all cores
7z b -mmt1           # one thread

sysbench cpu --threads=1 --time=60 run
sysbench cpu --threads=4 --time=60 run
sysbench cpu --threads=8 --time=60 run

openssl speed -elapsed -seconds 5 aes-256-cbc sha256
openssl speed -elapsed -multi 8 -seconds 5 aes-256-cbc sha256

tinymembench
mbw -n 5 256

# storage: test file in the home folder (delete it afterwards)
F=~/fiotest
fio --name=seqread   --filename=$F --size=1G --rw=read      --bs=1M --direct=1 --ioengine=libaio --iodepth=8  --runtime=30 --time_based
fio --name=seqwrite  --filename=$F --size=1G --rw=write     --bs=1M --direct=1 --ioengine=libaio --iodepth=8  --runtime=30 --time_based
fio --name=randread  --filename=$F --size=1G --rw=randread  --bs=4k --direct=1 --ioengine=libaio --iodepth=32 --runtime=30 --time_based
fio --name=randwrite --filename=$F --size=1G --rw=randwrite --bs=4k --direct=1 --ioengine=libaio --iodepth=32 --runtime=30 --time_based
rm -f $F

# temperatures and clocks
cat /sys/class/thermal/thermal_zone0/temp /sys/class/thermal/thermal_zone1/temp
cat /sys/devices/system/cpu/cpufreq/policy0/scaling_cur_freq /sys/devices/system/cpu/cpufreq/policy4/scaling_cur_freq
```

Network, server on the board:

```
iperf3 -s -B 192.168.2.147%end1      # corner Ethernet port
iperf3 -s -B 192.168.2.32%wlan0      # Wi-Fi
```

On the Windows PC (PowerShell, in `tools\iperf3\`):

```
.\iperf3.exe -c 192.168.2.147 -B 192.168.2.116 -t 20       # PC -> board
.\iperf3.exe -c 192.168.2.147 -B 192.168.2.116 -t 20 -R    # board -> PC
```

Raw logs from this run are in `<workspace>\benchmarks\` (`cpu-ram.log`, `monitor.log`,
`tinymembench.log`, iperf3 server logs, and the runner script `run-bench.sh`).
