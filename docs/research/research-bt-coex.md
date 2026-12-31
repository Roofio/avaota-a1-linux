# Research: Bluetooth audio kills 2.4 GHz Wi-Fi (Avaota-A1, AIC8800D80)

Dec 29, 2026. Status: reproduced with A2DP-only audio; the Wi-Fi firmware itself drops the 2.4 GHz link. Workaround: use 5 GHz Wi-Fi.

## Facts from the board (read-only)
- Chip AIC8800D80 (SDIO C8A1:0082/0182), firmware `fmacfw_8800d80_u02.bin`, BT patch Aug 01 2025 (git a26f071).
  Driver radxa-pkg/aic8800 `5.0+git20260123.5f7be68d-12` (Armbian aic8800-sdio-dkms).
- One antenna: schematic v1.7 sheet 10, module U9 "AIC8800D" goes through a single RF/ANT pin to connector RF1,
  so 2.4 GHz Wi-Fi and BT must take turns.
- Timeline (ET): 08:40:13 the JBL connects and opens **HFP (hands-free)** over RFCOMM as well as A2DP.
  08:40:15 AVRCP comes up. Wi-Fi goes silent. 08:40:55 wpa_supplicant `CTRL-EVENT-DISCONNECTED reason=1`
  (unspecified), with no driver error. 08:41:04 HFP drops. 08:41:10 Wi-Fi rejoins 2.4 GHz.
- Driver debug level is 0, so the driver's own disconnect reason was never printed.

## Ruled out or unlikely
- btmode 5: Armbian uses the same value as the vendor BSP (AvaotaSBC linux-5.15/6.6), and the firmware table also stores 5.
- Coexistence off: no. `CONFIG_COEX=y`, and `MM_SET_COEX_REQ` is sent (bt_on=1, enable_nullcts=1).
- Wi-Fi power save is off, BT low-power mode is 0, and the 150 MHz SDIO bus clock is unrelated to the radio.
- A2DP codec/bitpool: the drop starts before any audio plays.

## Experiments to run (need Ethernet or the serial console, since Wi-Fi drops)
1. A2DP only, no HFP: add `~/.config/wireplumber/wireplumber.conf.d/81-a2dp-only.conf` with
   `monitor.bluez.properties = { bluez5.roles = [ a2dp_sink a2dp_source ] }`, then `systemctl --user restart wireplumber`.
2. Driver logging: `echo 3 | sudo tee /sys/module/aic8800_fdrv/parameters/aicwf_dbg_level` (resets on reboot).
3. Log to disk during the test: `journalctl -f -o short-precise`, plus `btmon -w`, `iw dev wlan0 link`, `hcitool con`.
4. Non-audio BT link (keyboard or file transfer): does any classic connection trigger it?
5. Vendor kernel image on microSD: same test. Does it also fail?

## Upstream
No matching report was found (radxa-pkg/aic8800, AvaotaSBC). The upstream BT driver RFC says coexistence
"has not been validated": https://lore.kernel.org/linux-devicetree/178954773705.2.3446471521233620446@bedmex.com/T/
File it at radxa-pkg/aic8800 or the Armbian forum, with versions, the timeline, the single-antenna detail, the fact
that 5 GHz works, and the HFP-off and vendor-kernel results.
Sources: https://github.com/AvaotaSBC/Avaota-A1/tree/master/hardware/v1.7/01_SCH · https://github.com/AvaotaSBC/linux ·
https://github.com/radxa-pkg/aic8800

## Experiments on kernel 7.4 (Dec 29, 2026, 2:10 PM)

Run over end1 Ethernet. The JBL Clip 3 was switched off, so the speaker tests could not be run yet.

- **A2DP-only setting works.** With `81-a2dp-only.conf` in place, the board stopped offering the Handsfree (HFP)
  profiles and kept Audio Source/Sink. The file was removed afterwards.
- **Driver logging works.** `aicwf_dbg_level=3` prints `AICWFDBG` connect and disconnect reasons. It was set back to 0.
- **Bluetooth scanning alone hurts 2.4 GHz Wi-Fi.** Pings to the router:

| Wi-Fi band | No Bluetooth activity | During Bluetooth scan |
| --- | --- | --- |
| 2.4 GHz (2462 MHz) | 0% loss, 4.9 ms average | 10% loss, 243 ms average, up to 1.2 s |
| 5 GHz (5180 MHz) | 0% loss, 4.0 ms average | 0% loss, 1.1 ms average |

  The 2.4 GHz link stayed connected. So any Bluetooth radio use competes with 2.4 GHz Wi-Fi, not only audio.
  Log: `benchmarks\bt-coex\scan-klog.txt`.
- **Non-audio link:** no other Bluetooth device was available to connect to. The PC's USB-BT500 adapter did not answer.

## Speaker test with A2DP only (Dec 29, 2026, 2:57-3:01 PM)

Kernel `7.4.0-edge-sunxi64`, run over end1 Ethernet with `tools\coex-speaker.sh`. HFP was turned off
(the board offered no Handsfree profiles), and a quiet tone was streamed to the JBL Clip 3 over A2DP for 60 s
while pinging the router. `aicwf_dbg_level=3` was on.

Speaker link: connected right away. `hcitool rssi` read -38 to -46. For classic Bluetooth this number is relative
to the radio's preferred range, not an absolute dBm value. Link quality was 209-217 out of 255, and Bluetooth
pings had 0% loss.

| Wi-Fi band | Before speaker | While streaming A2DP | After speaker disconnected |
| --- | --- | --- | --- |
| 5 GHz (5180 MHz) | 0% loss, 3.9 ms avg | 0% loss (120/120), 1.6 ms avg, 55.5 ms max | 0% loss, 1.1 ms avg |
| 2.4 GHz (2462 MHz) | 0% loss, 5.3 ms avg | 95% loss (6/120); only the first 2 s got through | 0% loss, 7.2 ms avg |

What happened on 2.4 GHz (times ET):

- 14:59:31 the speaker connected.
- 14:59:36 audio streaming started.
- 14:59:41 last successful ping.
- 14:59:56 the Wi-Fi firmware reported `rwnx_rx_sm_disconnect_ind reason code:1` (unspecified). Linux had not
  asked for a disconnect. wpa_supplicant logged `CTRL-EVENT-DISCONNECTED reason=1`.
- Wi-Fi stayed down for the rest of the stream, with no reconnect attempt logged.
- 15:00:48 the speaker was disconnected.
- 15:00:57 Wi-Fi rejoined 2.4 GHz.

**Conclusion:** HFP is not the cause. Plain A2DP audio is enough to knock out 2.4 GHz Wi-Fi, and the drop comes
from the chip's firmware. The workaround is still 5 GHz Wi-Fi. Logs are in `benchmarks\bt-coex\`.

Not tested: a non-audio Bluetooth link and the vendor kernel.

Draft bug report (not filed): `draft-bt-coex-bug-report.md`.
