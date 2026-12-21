#!/bin/bash
# boot/mkboot.sh: wrap a gzip'd kernel Image into an Android boot image v4 for boot_a.
#   boot/mkboot.sh linux   [Image.gz] [out.img]   default: work/kernel/dist/Image.gz -> work/boot/boot-linux.img
#   boot/mkboot.sh stock   [Image]    [out.img]   default: work/kernel/ci/Image (Google's 14119954 CI kernel)
#                                                 -> work/boot/boot-stock-restore.img (rollback, see docs/03)
# Header values copied from the vendor firmware's boot.img (v4, os 12.0.0, patch level 2025-09, empty cmdline).
# The iPlay50 reference LK ignored the boot.img ramdisk and cmdline; T1101 LK behavior is not
# verified yet, so "linux" carries no ramdisk and the stage0 initramfs + rdinit= live inside the
# kernel. "stock" requires RAMDISK=<stock generic ramdisk>; the safest Main restore is the
# original boot.img from the stock ROM zip (do not flash a no-ramdisk rebuild as "stock").
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
MKBOOTIMG=${MKBOOTIMG:-$REPO/work/mkbootimg/mkbootimg.py}
mode=${1:?usage: mkboot.sh linux|stock [kernel] [out.img]}
mkdir -p "$REPO/work/boot"
HDR=(--header_version 4 --os_version 12.0.0 --os_patch_level 2025-09 --cmdline '')
case $mode in
linux)
	K=${2:-$REPO/work/kernel/dist/Image.gz}; OUTIMG=${3:-$REPO/work/boot/boot-linux.img}
	python3 -I "$MKBOOTIMG" "${HDR[@]}" --kernel "$K" --output "$OUTIMG" ;;
stock)
	K=${2:-$REPO/work/kernel/ci/Image}; OUTIMG=${3:-$REPO/work/boot/boot-stock-restore.img}
	[ -n "${RAMDISK:-}" ] || { echo "mkboot.sh stock: set RAMDISK=<stock generic ramdisk>, or use the original boot.img from the stock ROM" >&2; exit 2; }
	gzip -9 -n -c "$K" > "$OUTIMG.Image.gz"
	python3 -I "$MKBOOTIMG" "${HDR[@]}" --kernel "$OUTIMG.Image.gz" --ramdisk "$RAMDISK" --output "$OUTIMG"
	rm -f "$OUTIMG.Image.gz" ;;
*) echo "usage: mkboot.sh linux|stock [kernel] [out.img]" >&2; exit 2 ;;
esac
[ "$(stat -c %s "$OUTIMG")" -le $((64 * 1024 * 1024)) ] || { echo "image larger than the 64 MiB boot partition" >&2; exit 1; }
sha256sum "$OUTIMG"
