# Allwinner A523/A527/T527 Speed-Bin Inspector

`avaota-speedbin.sh` is a strictly **read-only** script that reads SID efuse offsets `0x00` (market ID) and `0x48` (speed grade code) via `/sys/bus/nvmem/devices/sunxi-sid0/nvmem` (with `devmem` fallback) and prints the Allwinner-approved CPU and GPU speed limits for the board.

```sh
sudo sh speedbin/avaota-speedbin.sh
```
