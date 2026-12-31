# Avaota-A1: Bluetooth and Bluetooth speakers

Verified Dec 29, 2026 (Armbian trixie minimal, kernel 7.3.11-edge, booted from eMMC) with a JBL Clip 3.

## Known issue: Bluetooth audio knocks out 2.4 GHz Wi-Fi
The Wi-Fi and Bluetooth share one chip (AIC8800, `aic8800-sdio`) and one antenna. While a Bluetooth speaker was
connected and the board was on 2.4 GHz Wi-Fi (channel 11), Wi-Fi went completely silent (no ping, no SSH).
About 15 s after the speaker was turned off, the Wi-Fi driver reset itself and rejoined.
**Workaround: put the board on your router's 5 GHz network.** On 5 GHz (5180 MHz) the speaker connected and
played music while SSH kept working.

## 1. Check that Bluetooth is up
```
sudo rfkill list bluetooth          # Soft/Hard blocked: no
sudo bluetoothctl show              # Powered: yes
```

## 2. Install the audio pieces (minimal images don't have them)
```
sudo apt install pipewire pipewire-pulse wireplumber libspa-0.2-bluetooth pulseaudio-utils
sudo loginctl enable-linger $USER   # start your audio services at boot, even with no one logged in
systemctl --user enable --now pipewire pipewire-pulse wireplumber
```
On a headless board (SSH only), WirePlumber turns Bluetooth audio off because no one is "sitting" at the board.
Without this setting, connecting fails with `br-connection-profile-unavailable`:
```
mkdir -p ~/.config/wireplumber/wireplumber.conf.d
cat > ~/.config/wireplumber/wireplumber.conf.d/80-headless-bluetooth.conf <<'CONF'
wireplumber.profiles = {
  main = {
    monitor.bluez.seat-monitoring = disabled
  }
}
CONF
systemctl --user restart wireplumber
```

## 3. Pair the speaker
Put the speaker in pairing mode (JBL: hold the Bluetooth button until it beeps and blinks), then:
```
sudo bluetoothctl
  scan on            # wait for "JBL Clip 3" to show up, note its address
  pair XX:XX:XX:XX:XX:XX
  trust XX:XX:XX:XX:XX:XX    # optional: reconnect automatically when it's turned on
  connect XX:XX:XX:XX:XX:XX
  quit
```

## 4. Play sound
```
pactl list short sinks                          # look for bluez_output....
paplay -d bluez_output.XX_XX_XX_XX_XX_XX.1 music.ogg
```

## Notes
- iPhones show "can no longer connect" when you try to pair one with the board. That's expected: iPhones only
  pair with devices that offer something they use (headphones, keyboards, car audio). The board's radio still
  saw the iPhone, so it's not a fault.
- A 12-second scan found 10 nearby devices, so receiving works too.

## Bonus: internet radio over SSH
Verified Dec 29, 2026: playing a free internet radio stream through the JBL from an SSH session.
```
sudo apt install mpv
mpv --no-video https://ice1.somafm.com/groovesalad-128-mp3     # q = quit, 9/0 = volume
nohup mpv --no-video https://ice1.somafm.com/groovesalad-128-mp3 >/dev/null 2>&1 &   # keeps playing after you log out
pkill mpv                                                        # stop it
```
SomaFM is free, listener-supported radio. `pyradio` is a menu-style terminal radio player if you'd rather browse stations by name.
