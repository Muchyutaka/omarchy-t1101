#!/bin/sh
# Mount Main's vendor_a (erofs) and vendor_dlkm_a (ext4, read-only without journal replay) from the
# single extents inside the `super` partition, and locate the init_boot_b scratch partition.
# On Linux Main the partition is named `super`; never use m2_* names here.
# Extents are read from the LP metadata on the partition at runtime; no firmware-specific
# offsets are hard-coded (an OTA can move them).
part() { for d in /sys/class/block/*; do grep -q "^PARTNAME=$1$" "$d/uevent" 2>/dev/null && { echo "/dev/$(basename "$d")"; return; }; done; }
SUPER=$(part super)
[ -b "$SUPER" ] || { echo "mount-vendor: PARTNAME=super not found" >&2; exit 1; }
EXTENTS=$(python3 - "$SUPER" <<'PY'
import struct
import sys

SECTOR = 512
RESERVED = 4096          # LP_PARTITION_RESERVED_BYTES
GEOMETRY = 4096          # LP_METADATA_GEOMETRY_SIZE
WANT = ("vendor_dlkm_a", "vendor_a")


def fail(msg):
    sys.exit(msg)


with open(sys.argv[1], "rb") as f:
    f.seek(RESERVED)
    geom = f.read(GEOMETRY)
    if len(geom) < 44 or struct.unpack_from("<I", geom, 0)[0] != 0x616C4467:
        fail("no LP geometry magic at 4096")
    meta_max, slots, _lbs = struct.unpack_from("<III", geom, 8 + 32)
    if meta_max < 256 or meta_max > 1024 * 1024 or slots == 0:
        fail(f"unreasonable LP geometry: max metadata {meta_max}, slots {slots}")

    for slot in range(slots):
        f.seek(RESERVED + 2 * GEOMETRY + slot * meta_max)
        data = f.read(meta_max)
        if len(data) < 256 or struct.unpack_from("<I", data, 0)[0] != 0x414C5030:
            continue
        _major, _minor, hdr_size = struct.unpack_from("<HHI", data, 4)
        base = hdr_size
        tables = [struct.unpack_from("<III", data, 80 + 12 * i) for i in range(4)]
        (p_off, p_n, p_sz), (e_off, e_n, e_sz) = tables[0], tables[1]
        if p_sz < 52 or e_sz < 24:
            fail("invalid LP metadata table entry size")
        if base + max(p_off + p_n * p_sz, e_off + e_n * e_sz) > len(data):
            fail("LP metadata tables exceed metadata slot size")
        extents = [struct.unpack_from("<QIQI", data, base + e_off + i * e_sz) for i in range(e_n)]
        found = {}
        for i in range(p_n):
            e = base + p_off + i * p_sz
            name = data[e:e + 36].split(b"\0", 1)[0].decode()
            if name not in WANT:
                continue
            _attrs, first, num, _group = struct.unpack_from("<IIII", data, e + 36)
            if num != 1:
                fail(f"{name}: expected 1 extent, found {num} (multi-extent partitions need dmsetup)")
            nsec, ttype, tdata, _src = extents[first]
            if ttype != 0:
                fail(f"{name}: unsupported extent type {ttype}")
            found[name] = (tdata * SECTOR, nsec * SECTOR)
        if all(n in found for n in WANT):
            print(*(x for n in WANT for x in found[n]))
            break
    else:
        fail("missing single-extent vendor_a/vendor_dlkm_a in LP metadata")
PY
) || { echo "mount-vendor: cannot read LP metadata from $SUPER" >&2; exit 1; }
set -- $EXTENTS
[ $# -eq 4 ] || { echo "mount-vendor: unexpected LP metadata output: $EXTENTS" >&2; exit 1; }
VDLK_OFF=$1
VDLK_SIZE=$2
V_OFF=$3
V_SIZE=$4
mkdir -p /vendor /vendor_dlkm
grep -q " /vendor_dlkm " /proc/mounts || {
	L=$(losetup -f) || exit 1
	losetup -r -o "$VDLK_OFF" --sizelimit "$VDLK_SIZE" "$L" "$SUPER" || exit 1
	mount -t ext4 -o ro,noload,nodev,nosuid "$L" /vendor_dlkm || exit 1
}
grep -q " /vendor " /proc/mounts || {
	L=$(losetup -f) || exit 1
	losetup -r -o "$V_OFF" --sizelimit "$V_SIZE" "$L" "$SUPER" || exit 1
	mount -t erofs -o ro,nodev,nosuid "$L" /vendor || exit 1
}
grep -E " /vendor(_dlkm)? " /proc/mounts
