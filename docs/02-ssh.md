# Avaota-A1: Connecting over SSH

Tested from Windows 11 (built-in OpenSSH client) to Armbian 7.3.11-edge on Dec 28, 2026.

## 1. Find the board's IP address

The Armbian login banner shows it, for example:

```
IPv4:        (LAN) 192.168.2.32
```

You can also run `ip -br addr` on the board, or check your router's list of connected devices (the hostname is `avaota-a1`).

Tip: in your router, give the board a DHCP reservation so the IP never changes.

## 2. Connect

Windows 10/11, macOS and Linux all include an SSH client. Open PowerShell or Terminal and run:

```
ssh <your-user>@192.168.2.32
```

- The first time, it asks whether you trust the host key. Type `yes`.
- Enter the password you set for that user during first-run setup.
- Use your normal user, not root. Run admin commands with `sudo`.

To leave the session, type `exit`.

## 3. Optional: log in without a password (SSH key)

On your PC, create a key once (press Enter to accept the defaults):

```
ssh-keygen -t ed25519
```

Copy the public key to the board.

Windows PowerShell:

```
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh <your-user>@192.168.2.32 "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```

macOS / Linux:

```
ssh-copy-id <your-user>@192.168.2.32
```

Now `ssh <your-user>@192.168.2.32` logs in without asking for a password.

If you imported keys from your GitHub username during first-run setup, this already works for any PC whose key is on your GitHub account.

## 4. Optional: a shortcut name

Add this to `~/.ssh/config` on your PC (`C:\Users\<you>\.ssh\config` on Windows):

```
Host avaota
    HostName 192.168.2.32
    User <your-user>
```

Then just run `ssh avaota`.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `Connection timed out` | Check the IP, and that your PC and the board are on the same network. |
| `Connection refused` | SSH isn't running yet; wait a minute after boot, or check `systemctl status ssh` on the board. |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Normal after reflashing. Run `ssh-keygen -R 192.168.2.32` on your PC and connect again. |
| `Permission denied` | Wrong username or password. Usernames are lowercase. |

## Connect by name instead of IP address
Verified Dec 29, 2026. The board announces its hostname on your home network with mDNS (Avahi), so you don't
need to know its IP address, which can change:
```
ssh <your-user>@avaota-a1.local
```
If it doesn't resolve, install and start Avahi on the board:
```
sudo apt install avahi-daemon libnss-mdns
sudo systemctl enable --now avahi-daemon
```
This works from macOS and Linux out of the box, and from Windows 10/11 (PowerShell `ssh`). If your network
blocks mDNS, set a DHCP reservation for the board in your router instead.
