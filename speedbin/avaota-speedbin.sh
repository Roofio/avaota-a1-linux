#!/bin/sh
# avaota-speedbin.sh - show the factory speed grade ("speed bin") of an
# Allwinner A523/A527/T527 chip, e.g. on the Pine64 Yuzuki Avaota-A1, and the
# maximum CPU and GPU speeds Allwinner approves for that grade.
#
# READ-ONLY: this script never writes to any file, register or setting.
#
# Usage:  sudo sh avaota-speedbin.sh
#
# Sources for the tables below:
#  CPU decode : Armbian sunxi-7.4 kernel, drivers/cpufreq/sun50i-cpufreq-nvmem.c
#               (sun55i_a523_efuse_xlate), from Allwinner BSP
#               bsp/drivers/cpufreq/sun50i-cpufreq-nvmem.c (sun55iw3_nvmem_xlate)
#  CPU tables : Armbian sunxi-7.4, arch/arm64/boot/dts/allwinner/sun55i-a523-cpu-opp.dtsi
#               (from BSP vf table V0.71)
#  GPU decode : AvaotaSBC/linux linux-6.6, bsp/drivers/gpu/panfrost/panfrost_devfreq.c
#               (sunxi_get_gpu_opp_table_name) and
#               arch/arm64/boot/dts/allwinner/sun55iw3p1.dtsi (gpu_vf_mapping_table)
#  GPU table  : AvaotaSBC/linux linux-6.6, arch/arm64/boot/dts/allwinner/sun55iw3p1.dtsi
#               (gpu_opp_table)

SID_NVMEM=""
for d in /sys/bus/nvmem/devices/*sid*; do
	[ -e "$d/nvmem" ] && SID_NVMEM="$d/nvmem" && break
done

# Read a 32-bit little-endian word from the SID (efuse) at byte offset $1.
# Sets WORD (decimal) and returns 0 on success.
read_sid_word() {
	off=$1
	WORD=""
	if [ -n "$SID_NVMEM" ] && [ -r "$SID_NVMEM" ]; then
		# The nvmem sysfs file only accepts reads of whole 4-byte words
		# (bs=1 fails with "Invalid argument"), so read with bs=4.
		b=$(dd if="$SID_NVMEM" bs=4 skip=$(( off / 4 )) count=1 2>/dev/null | od -An -tu1)
		set -- $b
		if [ $# -eq 4 ]; then
			WORD=$(( $1 + $2 * 256 + $3 * 65536 + $4 * 16777216 ))
			return 0
		fi
	fi
	# Fallback: read the SID memory window directly. On the A523 family the
	# efuse data is mapped at SID base 0x03006000 + 0x200 (sun50i-a64-sid layout).
	addr=$(printf '0x%08x' $(( 0x03006200 + off )))
	v=""
	if command -v devmem >/dev/null 2>&1; then
		v=$(devmem "$addr" 32 2>/dev/null)
	elif command -v busybox >/dev/null 2>&1 && busybox --list 2>/dev/null | grep -qx devmem; then
		v=$(busybox devmem "$addr" 32 2>/dev/null)
	fi
	case "$v" in
		0x*) WORD=$(( v )); return 0 ;;
	esac
	return 1
}

mhz_khz() { echo $(( $1 / 1000 )); }   # kHz -> MHz
mhz_hz() { echo $(( $1 / 1000000 )); } # Hz -> MHz

echo "=== Avaota-A1 / Allwinner A523-A527-T527 chip speed grade check ==="
echo "This script only reads. It does not change anything."
echo

compat=$(tr '\0' ' ' < /proc/device-tree/compatible 2>/dev/null)
echo "Board:  $compat"
echo "Kernel: $(uname -r)"
case "$compat" in
	*sun55i-t527*|*sun55i-a527*|*sun55i-a523*|*sun55iw3*) ;;
	*) echo "WARNING: this does not look like an A523/A527/T527 board. The tables below may not apply." ;;
esac
echo

# ---------------- efuse ----------------
echo "--- Factory grade (efuse) ---"

SRC=""
if [ -n "$SID_NVMEM" ] && [ -r "$SID_NVMEM" ]; then
	SRC="nvmem sysfs ($SID_NVMEM)"
elif [ -n "$SID_NVMEM" ]; then
	SRC="nvmem sysfs ($SID_NVMEM), not readable without root"
fi

DVFS=""; MARKET=""
if read_sid_word 72; then DVFS=$WORD; fi
if read_sid_word 0; then MARKET=$(( WORD & 0xffff )); fi

if [ -n "$DVFS" ] && [ -n "$SID_NVMEM" ] && [ -r "$SID_NVMEM" ]; then
	echo "Read from: $SRC"
elif [ -n "$DVFS" ]; then
	echo "Read from: direct memory read of the SID window (devmem/busybox), because nvmem was not usable"
	[ -n "$SRC" ] && echo "  ($SRC)"
else
	echo "Could not read the efuse."
	if [ -n "$SID_NVMEM" ]; then echo "  nvmem device found: $SID_NVMEM, but reading it failed"; else echo "  no *sid* nvmem device found under /sys/bus/nvmem/devices/"; fi
	if ! command -v devmem >/dev/null 2>&1 && ! command -v busybox >/dev/null 2>&1; then
		echo "  fallback tools devmem/busybox are not installed"
	fi
fi

CPU_SPEED=""; GPU_BIN=""; GPU_NOTE=""
if [ -n "$DVFS" ]; then
	repl=$(( (DVFS >> 12) & 0xff ))
	orig=$(( (DVFS >> 4) & 0xff ))
	if [ "$repl" -ne 0 ]; then code=$repl; which="replacement code, bits [19:12]"; else code=$orig; which="original code, bits [11:4]"; fi
	printf 'SID offset 0x48 = 0x%08x  (original code 0x%02x, replacement code 0x%02x)\n' "$DVFS" "$orig" "$repl"
	printf 'Code used: 0x%02x (%s; the replacement code wins when it is not zero)\n' "$code" "$which"
	[ -n "$MARKET" ] && printf 'SID offset 0x00, low 16 bits (market id) = 0x%04x\n' "$MARKET"

	# CPU speed bin (Armbian sun55i_a523_efuse_xlate)
	CPU_VF=""
	case "$code" in
		0)   CPU_SPEED=0; CPU_VF="unprogrammed" ;;
		1)   CPU_SPEED=0; CPU_VF="vf0100" ;;
		2)   CPU_SPEED=0; CPU_VF="vf0200" ;;
		18)  CPU_SPEED=0; CPU_VF="vf0201" ;;
		33)  CPU_SPEED=1; CPU_VF="vf0102" ;;
		4)   CPU_SPEED=2; CPU_VF="vf0300" ;;
		20)  CPU_SPEED=2; CPU_VF="vf0301" ;;
		36)  CPU_SPEED=3; CPU_VF="vf0302" ;;
		5)   CPU_SPEED=4; CPU_VF="vf0400" ;;
		6)   CPU_SPEED=5; CPU_VF="vf0500" ;;
		38)  CPU_SPEED=6; CPU_VF="vf0502" ;;
		*)   CPU_SPEED=""; CPU_VF="" ;;
	esac
	if [ "$code" -eq 0 ]; then
		echo "Note: the grade code is 0 (unprogrammed). Allwinner's driver then picks vf0100 or"
		echo "      vf0201 from other fuses; both are CPU speed0. For the GPU, bin 0 is only used"
		echo "      when the market id is 0x5200, otherwise the GPU driver keeps its default bin 1."
	fi

	# GPU bin (vendor panfrost_devfreq.c sunxi_get_gpu_opp_table_name)
	if [ "$code" -eq 0 ] && [ "$MARKET" = "20992" ]; then
		GPU_BIN=0; GPU_NOTE="market id 0x5200 with code 0"
	else
		case "$code" in
			1)  GPU_BIN=1 ;;
			2)  GPU_BIN=2 ;;
			18) GPU_BIN=21 ;;
			4)  GPU_BIN=3 ;;
			20) GPU_BIN=31 ;;
			5)  GPU_BIN=4 ;;
			6)  GPU_BIN=5 ;;
			*)  GPU_BIN=1; GPU_NOTE="code not in Allwinner's GPU table, so the vendor driver keeps its default bin 1" ;;
		esac
		if [ "$code" -eq 0 ] && [ -z "$MARKET" ]; then
			GPU_BIN=""; GPU_NOTE="code is 0 and the market id could not be read"
		fi
	fi
fi
echo

# ---------------- GPU voltage ----------------
GPU_MV=""
for r in /sys/class/regulator/regulator.*; do
	[ -r "$r/name" ] || continue
	if [ "$(cat "$r/name")" = "vdd-gpu-sys" ]; then
		uv=$(cat "$r/microvolts" 2>/dev/null)
		[ -n "$uv" ] && GPU_MV=$(( uv / 1000 ))
	fi
done

# ---------------- CPU ----------------
echo "--- CPU ---"
LMAX=""; BMAX=""
if [ -n "$CPU_SPEED" ]; then
	case "$CPU_SPEED" in
		0|2|4|5) LMAX=1416 ;;
		1|3|6)   LMAX=1008 ;;
	esac
	case "$CPU_SPEED" in
		0|1|2|3|4) BMAX=1800 ;;
		5|6)       BMAX=1584 ;;
	esac
	echo "Your chip grade: CPU speed$CPU_SPEED (Allwinner table $CPU_VF)"
	echo "Allwinner-approved maximum: little cores 0-3 up to $LMAX MHz, big cores 4-7 up to $BMAX MHz"
	echo "  (Armbian sun55i-a523-cpu-opp.dtsi, from Allwinner vf table V0.71)"
elif [ -n "$DVFS" ]; then
	printf 'Your chip grade: unknown (code 0x%02x is not in the known CPU table)\n' "$code"
	echo "Allwinner-approved maximum: unknown"
	echo "  (Armbian's driver treats an unknown code as speed0 and prints a warning in dmesg)"
else
	echo "Your chip grade: unknown (efuse not read)"
fi
if command -v dmesg >/dev/null 2>&1; then
	kb=$(dmesg 2>/dev/null | grep -o 'Using CPU speed bin speed[0-9]*' | tail -n 1)
	[ -n "$kb" ] && echo "Kernel says: $kb"
	dmesg 2>/dev/null | grep -q 'unknown A523 speed grade' && echo "Kernel says: unknown A523 speed grade (see dmesg)"
fi
for p in /sys/devices/system/cpu/cpufreq/policy*; do
	[ -d "$p" ] || continue
	n=$(basename "$p")
	cpus=$(cat "$p/affected_cpus" 2>/dev/null)
	hmax=$(cat "$p/cpuinfo_max_freq" 2>/dev/null)
	smax=$(cat "$p/scaling_max_freq" 2>/dev/null)
	cur=$(cat "$p/scaling_cur_freq" 2>/dev/null)
	gov=$(cat "$p/scaling_governor" 2>/dev/null)
	line="This kernel, $n (cores $cpus):"
	[ -n "$hmax" ] && line="$line hardware max $(mhz_khz "$hmax") MHz;"
	[ -n "$smax" ] && line="$line current limit $(mhz_khz "$smax") MHz;"
	[ -n "$cur" ] && line="$line now $(mhz_khz "$cur") MHz"
	[ -n "$gov" ] && line="$line (governor $gov)"
	echo "$line"
	case "$n" in
		policy0) appr=$LMAX ;;
		policy4) appr=$BMAX ;;
		*) appr="" ;;
	esac
	if [ -n "$appr" ] && [ -n "$hmax" ]; then
		hm=$(mhz_khz "$hmax")
		if [ "$hm" -gt "$appr" ]; then
			echo "  NOTE: this kernel's hardware max ($hm MHz) is above the approved $appr MHz."
		elif [ "$hm" -lt "$appr" ]; then
			echo "  Approved up to $appr MHz, but this kernel's hardware max is $hm MHz."
		else
			echo "  This kernel's hardware max matches the approved $appr MHz."
		fi
	fi
done
[ -d /sys/devices/system/cpu/cpufreq/policy0 ] || echo "This kernel: no cpufreq policies found (CPU frequency scaling is off; cores stay at the boot speed)."
echo

# ---------------- GPU ----------------
echo "--- GPU (Mali-G57) ---"
GMAX=""
if [ -n "$GPU_BIN" ]; then
	if [ -z "$GPU_MV" ]; then
		echo "GPU voltage (vdd-gpu-sys): unknown"
	else
		echo "GPU voltage (vdd-gpu-sys): $GPU_MV mV"
	fi
	if [ -n "$GPU_NOTE" ]; then
		echo "Your chip grade: GPU bin $GPU_BIN ($GPU_NOTE)"
	else
		echo "Your chip grade: GPU bin $GPU_BIN"
	fi
	if [ "$GPU_MV" = "920" ]; then
		case "$GPU_BIN" in
			0) GMAX=600 ;;
			4) GMAX=744 ;;
			1|2|3|5|21|31) GMAX=696 ;;
		esac
	elif [ "$GPU_MV" = "900" ]; then
		case "$GPU_BIN" in
			0) GMAX=648 ;;
			*) GMAX=600 ;;
		esac
	fi
	if [ -n "$GMAX" ]; then
		echo "Allwinner-approved maximum: $GMAX MHz (vendor GPU table vf$GPU_BIN$GPU_MV, at $GPU_MV mV)"
		echo "  Every chip is approved for 150/200/300/400/600 MHz; higher speeds depend on the grade."
	else
		echo "Allwinner-approved maximum: unknown (the vendor table only lists 900 mV and 920 mV GPU voltages)"
	fi
else
	echo "Your chip grade: unknown (efuse not read)"
fi
found=0
for g in /sys/class/devfreq/*gpu*; do
	[ -d "$g" ] || continue
	found=1
	af=$(cat "$g/available_frequencies" 2>/dev/null)
	cf=$(cat "$g/cur_freq" 2>/dev/null)
	if [ -n "$af" ]; then
		list=""; top=0
		for f in $af; do
			m=$(mhz_hz "$f"); list="$list $m"; [ "$m" -gt "$top" ] && top=$m
		done
		echo "This kernel currently allows up to $top MHz (available_frequencies:$list MHz)"
		[ -n "$cf" ] && echo "GPU speed right now: $(mhz_hz "$cf") MHz"
		if [ -n "$GMAX" ]; then
			if [ "$top" -gt "$GMAX" ]; then
				echo "NOTE: this kernel allows more than the approved $GMAX MHz."
			elif [ "$top" -lt "$GMAX" ]; then
				echo "Your chip is approved up to $GMAX MHz, but this kernel stops at $top MHz."
			else
				echo "This kernel's limit matches the approved $GMAX MHz."
			fi
		fi
	else
		echo "This kernel: GPU devfreq found but no available_frequencies."
	fi
done
if [ "$found" -eq 0 ]; then
	echo "This kernel: no GPU devfreq (GPU speed scaling is off; the GPU stays at its boot speed, 432 MHz on stock Armbian)."
fi
echo

# ---------------- temperatures ----------------
echo "--- Temperatures ---"
for z in /sys/class/thermal/thermal_zone*; do
	[ -r "$z/temp" ] || continue
	t=$(cat "$z/temp" 2>/dev/null)
	ty=$(cat "$z/type" 2>/dev/null)
	[ -n "$t" ] && printf '%-14s %d.%d C\n' "$ty" $(( t / 1000 )) $(( (t % 1000) / 100 ))
done
echo

echo "WARNING: running the CPU or GPU faster than the approved maximum for your"
echo "chip grade is overclocking. It can cause crashes, hangs, overheating or"
echo "a shorter chip life. Two chips of the same grade can still behave differently."
