#!/usr/bin/env bash
# Build the T1101 Android boot v4 image. This script creates files only; it never flashes.
#
#   boot/mkboot.sh linux [Image.gz] [output.img]
#     Default: work/kernel/dist/Image.gz -> work/boot/boot-linux.img
#
#   boot/mkboot.sh stock [Image] [output.img]
#     Requires RAMDISK=<stock generic ramdisk>. For rollback, prefer the original
#     stock boot.img extracted from TECNO's ROM archive instead of rebuilding it.
#
# The Linux image embeds stage0 and rdinit in the kernel; its Android boot ramdisk
# is intentionally empty. Header values are T1101 stock v4, Android 12, 2025-09.
# The rebuilt image is a candidate only; LK behavior must be validated on device.
set -euo pipefail
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
MKBOOTIMG=${MKBOOTIMG:-$REPO/work/mkbootimg/mkbootimg.py}
mode=${1:?usage: mkboot.sh linux|stock [kernel] [output.img]}
mkdir -p "$REPO/work/boot"
HDR=(--header_version 4 --os_version 12.0.0 --os_patch_level 2025-09 --cmdline '')
case $mode in
  linux)
    K=${2:-$REPO/work/kernel/dist/Image.gz}
    OUTIMG=${3:-$REPO/work/boot/boot-linux.img}
    python3 -I "$MKBOOTIMG" "${HDR[@]}" --kernel "$K" --output "$OUTIMG"
    ;;
  stock)
    K=${2:-$REPO/work/kernel/ci/Image}
    OUTIMG=${3:-$REPO/work/boot/boot-stock-restore.img}
    [[ -n ${RAMDISK:-} ]] || {
      echo "Set RAMDISK=<stock generic ramdisk>, or use the original stock boot.img" >&2
      exit 2
    }
    gzip -9 -n -c "$K" >"$OUTIMG.Image.gz"
    python3 -I "$MKBOOTIMG" "${HDR[@]}" --kernel "$OUTIMG.Image.gz" --ramdisk "$RAMDISK" --output "$OUTIMG"
    rm -f "$OUTIMG.Image.gz"
    ;;
  *) echo "usage: mkboot.sh linux|stock [kernel] [output.img]" >&2; exit 2 ;;
esac
[[ $(stat -c %s "$OUTIMG") -le $((64 * 1024 * 1024)) ]] || {
  echo "Image is larger than the 64 MiB Main boot partition" >&2
  exit 1
}
sha256sum "$OUTIMG"
