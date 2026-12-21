#!/usr/bin/env bash
# Extract T1101 stock boot/vendor_boot/dtbo images for local inspection only.
# Usage: boot/unpack-firmware.sh <TECNO-T1101-ROM.zip>
# No command in this script flashes, modifies, or publishes firmware.
set -euo pipefail
ZIP=${1:?usage: unpack-firmware.sh <TECNO-T1101-ROM.zip>}
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
WORK=$REPO/work/firmware-t1101
UNPACK=${UNPACK_BOOTIMG:-$REPO/work/mkbootimg/unpack_bootimg.py}
[[ -f $ZIP && -f $UNPACK ]] || { echo "Missing stock zip or unpack_bootimg.py" >&2; exit 1; }
for cmd in python3 bsdtar gzip lz4 strings; do
  command -v "$cmd" >/dev/null || { echo "Missing tool: $cmd" >&2; exit 1; }
done
mkdir -p "$WORK/images"

python3 -I - "$ZIP" "$WORK/images" <<'PY'
from pathlib import Path
import sys
import zipfile

archive, out = Path(sys.argv[1]), Path(sys.argv[2])
wanted = {"boot.img", "vendor_boot.img", "dtbo.img", "init_boot.img"}
with zipfile.ZipFile(archive) as zf:
    found = {}
    for info in zf.infolist():
        base = Path(info.filename).name
        if base in wanted and not info.is_dir():
            if base in found:
                raise SystemExit(f"Ambiguous {base} entries in stock zip: {found[base]} and {info.filename}")
            found[base] = info.filename
    for required in ("boot.img", "vendor_boot.img"):
        if required not in found:
            raise SystemExit(f"Required T1101 image not found in zip: {required}")
    for base, member in found.items():
        with zf.open(member) as src, (out / base).open("wb") as dst:
            while block := src.read(1024 * 1024):
                dst.write(block)
        print(f"extracted {member} -> {out / base}")
PY

mkdir -p "$WORK/unpack-boot" "$WORK/unpack-vendor-boot"
python3 -I "$UNPACK" --boot_img "$WORK/images/boot.img" --out "$WORK/unpack-boot" \
  >"$WORK/unpack-boot/info.txt"
python3 -I "$UNPACK" --boot_img "$WORK/images/vendor_boot.img" --out "$WORK/unpack-vendor-boot"
mkdir -p "$WORK/kernel" "$WORK/ramdisk" "$WORK/vendor-ramdisk"
gzip -dc "$WORK/unpack-boot/kernel" >"$WORK/kernel/Image"
if [[ -s $WORK/unpack-boot/ramdisk ]]; then
  lz4 -dc "$WORK/unpack-boot/ramdisk" >"$WORK/ramdisk/ramdisk.cpio"
fi
if [[ -s $WORK/unpack-vendor-boot/vendor_ramdisk00 ]]; then
  lz4 -dc "$WORK/unpack-vendor-boot/vendor_ramdisk00" >"$WORK/vendor-ramdisk/vendor_ramdisk.cpio"
  bsdtar -tf "$WORK/vendor-ramdisk/vendor_ramdisk.cpio" >"$WORK/vendor-ramdisk-list.txt"
fi
{
  echo "Stock T1101 ROM archive: $ZIP"
  sha256sum "$WORK/images"/*.img
  strings "$WORK/kernel/Image" | grep -m1 '^Linux version 5' || true
} | tee "$WORK/summary.txt"
echo "Inspection files are private local work files under $WORK; do not publish vendor firmware."
