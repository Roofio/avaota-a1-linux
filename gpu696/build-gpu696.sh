#!/bin/bash
# build-gpu696.sh - rebuild the local 696 MHz GPU module (gpu696.ko) for a newly built kernel.
#
# Run inside WSL Ubuntu-24.04 as root, with the build image mounted at /srv/a1k:
#   /srv/a1k/enter.sh bash /a1/tools/build-gpu696.sh
#
# It uses the kernel tree that Armbian last built (cache/sources/linux-kernel-worktree/
# <version>__sunxi64__arm64). That tree must already be built (a normal "compile.sh kernel"
# build does this), because the module needs the kernel's prepared headers and Module.symvers.
#
# Output: F:\Hardware\avaota_a1\patches\gpu696\out\<kernel release>\gpu696.ko
# Nothing is copied to the board.

set -euo pipefail

A=/a1
[ -d "$A" ] || A=/mnt/f/Hardware/avaota_a1
SRC=$A/patches/gpu696
WT_BASE=/build/cache/sources/linux-kernel-worktree
[ -d "$WT_BASE" ] || WT_BASE=/srv/a1k/armbian-build/cache/sources/linux-kernel-worktree

KDIR="${KDIR:-$(ls -d "$WT_BASE"/*__sunxi64__arm64 2>/dev/null | sort -V | tail -1)}"
if [ -z "$KDIR" ] || [ ! -f "$KDIR/Makefile" ]; then
  echo "ERROR: kernel tree not found under $WT_BASE"; exit 1
fi
if [ ! -f "$KDIR/Module.symvers" ] || [ ! -f "$KDIR/include/config/kernel.release" ]; then
  echo "ERROR: $KDIR is not built yet. Build the kernel first."; exit 1
fi

KREL=$(cat "$KDIR/include/config/kernel.release")
OUT=$SRC/out/$KREL
B=/work/gpu696-build
rm -rf "$B"; mkdir -p "$B" "$OUT"

cp "$SRC/gpu696.c" "$SRC/gpu696.dts" "$B/"
echo 'obj-m += gpu696.o' > "$B/Makefile"

# Turn the 696 MHz overlay into a byte array that the module applies at runtime.
"$KDIR/scripts/dtc/dtc" -@ -I dts -O dtb -o "$B/gpu696.dtbo" "$B/gpu696.dts"
python3 - "$B/gpu696.dtbo" > "$B/ovl.h" <<'PY'
import sys
d = open(sys.argv[1], "rb").read()
print("static const unsigned char ovl[] = {")
for i in range(0, len(d), 16):
    print(",".join("0x%02x" % b for b in d[i:i+16]) + ",")
print("};")
PY

# LOCALVERSION must match how Armbian built the kernel (edge kernels use -edge-sunxi64).
LV="-${KREL#*-}"
make -C "$KDIR" -j"$(nproc)" ARCH=arm64 LOCALVERSION="$LV" CROSS_COMPILE=aarch64-linux-gnu- M="$B" modules

VM=$(modinfo -F vermagic "$B/gpu696.ko")
cp "$B/gpu696.ko" "$B/gpu696.dtbo" "$OUT/"
echo
echo "Kernel tree    : $KDIR"
echo "Kernel release : $KREL"
echo "Module vermagic: $VM"
case "$VM" in
  "$KREL "*) echo "vermagic matches the kernel release: OK" ;;
  *) echo "WARNING: vermagic does not start with $KREL" ;;
esac
echo "Saved to       : patches/gpu696/out/$KREL/gpu696.ko"
