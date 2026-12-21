#!/bin/sh
# Mount Main's vendor_a (erofs) and vendor_dlkm_a (ext4, read-only without journal replay) from the
# single extents inside the `super` partition, and locate the init_boot_b scratch partition.
# On Linux Main the partition is named `super`; never use m2_* names here.
part() { for d in /sys/class/block/*; do grep -q "^PARTNAME=$1$" "$d/uevent" 2>/dev/null && { echo "/dev/$(basename "$d")"; return; }; done; }
SUPER=$(part super)
[ -b "$SUPER" ] || { echo "mount-vendor: PARTNAME=super not found" >&2; exit 1; }
mkdir -p /vendor /vendor_dlkm
grep -q " /vendor_dlkm " /proc/mounts || {
	L=$(losetup -f) || exit 1
	losetup -r -o $((0x135700000)) "$L" "$SUPER" || exit 1
	mount -t ext4 -o ro,noload,nodev,nosuid "$L" /vendor_dlkm || exit 1
}
grep -q " /vendor " /proc/mounts || {
	L=$(losetup -f) || exit 1
	losetup -r -o $((0xfb400000)) "$L" "$SUPER" || exit 1
	mount -t erofs -o ro,nodev,nosuid "$L" /vendor || exit 1
}
echo "LOGDEV=$(part init_boot_b)" > /run/omarchy-parts
grep -E " /vendor(_dlkm)? " /proc/mounts
cat /run/omarchy-parts
