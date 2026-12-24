#!/bin/bash
# boot/preflight-and-backup.sh - read-only T1101/Morpheus preflight + backup.
#
# Run from a host with adb while Android is booted into ROM 2 / HyperOS
# (the active ROM owns the normal names; Main is parked as m2_*):
#   boot/preflight-and-backup.sh [local-output-dir]
# Or on-device in ROM 2 (Termux with root):
#   boot/preflight-and-backup.sh --local [local-output-dir]
#
# It NEVER writes to a block device. It reads partition metadata, runs lpdump/blkid,
# dumps small critical partitions (Main's m2_* including m2_boot.img, the rollback
# source, plus ROM 2's normal names for reference), saves super/m2_super head/tail
# and full sha256, and copies the backup to /sdcard/Download/t1101-backup-<stamp>/
# on the device.
#
# Root is required (KernelSU/Magisk su, or adb root on userdebug). If the device is not
# in the expected state (ROM 2 active with normal names; Main as m2_*) it still saves
# the evidence and exits 3 so you can inspect before flashing anything. Never restore
# Main from a boot_a.img captured while ROM 2 is active: that image is ROM 2's boot.
set -euo pipefail

MODE=host
if [ "${1:-}" = "--local" ]; then MODE=local; shift; fi
STAMP=$(date +%Y%m%d-%H%M%S)
NAME=t1101-backup-$STAMP
LOCAL=${1:-$PWD/$NAME}
FORCE=${FORCE:-0}

REMOTE_SCRIPT=$(mktemp "${TMPDIR:-/tmp}/t1101-remote.XXXXXX")
trap 'rm -f "$REMOTE_SCRIPT"' EXIT
cat > "$REMOTE_SCRIPT" <<'REMOTE_SH'
#!/system/bin/sh
# Runs as root on the T1101. Read-only with respect to block devices.
OUT=${1:?output dir}
STAMP=${2:-$(date +%Y%m%d-%H%M%S)}
FORCE=${FORCE:-0}
MAX_FULL_MB=${MAX_FULL_MB:-256}
FAIL=0
MORPHEUS=1

mkdir -p "$OUT" || { echo "cannot create $OUT"; exit 4; }
chmod 755 "$OUT" 2>/dev/null || true
LOG=$OUT/preflight.log
: > "$LOG"
say() { echo "$*" | tee -a "$LOG"; }
run() { echo "\$ $*" >> "$LOG"; "$@" >> "$LOG" 2>&1; echo "rc=$?" >> "$LOG"; }
have() { command -v "$1" >/dev/null 2>&1; }

BYNAME=
for d in /dev/block/by-name /dev/block/platform/bootdevice/by-name /dev/block/platform/soc/by-name; do
	if [ -d "$d" ]; then BYNAME=$d; break; fi
done
[ -n "$BYNAME" ] || { say "ERROR: no by-name directory"; exit 4; }

dev_of() {
	local d
	d=$(readlink -f "$BYNAME/$1" 2>/dev/null) || d=
	if [ -z "$d" ]; then d=$(ls -l "$BYNAME/$1" 2>/dev/null | sed -n 's/.* -> //p'); fi
	[ -n "$d" ] && echo "$d" || echo "$BYNAME/$1"
}
exists() { [ -e "$BYNAME/$1" ]; }
devname() { basename "$(dev_of "$1")"; }
size_bytes() {
	local n
	# Android's /system/bin/sh uses 32-bit arithmetic: (sectors * 512) wraps for
	# any partition over 4 GiB and produces a plausible but wrong size. Prefer
	# blockdev --getsize64; awk's double is exact for these values as a fallback.
	n=$(blockdev --getsize64 "$(dev_of "$1")" 2>/dev/null) || n=
	if [ -n "$n" ]; then echo "$n"; return 0; fi
	n=$(cat "/sys/class/block/$(devname "$1")/size" 2>/dev/null) || n=
	if [ -n "$n" ]; then
		awk -v n="$n" 'BEGIN { printf "%.0f\n", n * 512 }'
	else
		echo 0
	fi
}

STATE=$OUT/state.txt
{
	echo "T1101 preflight $STAMP"
	echo "date=$(date 2>/dev/null)"
	echo "uname=$(uname -a 2>/dev/null)"
	for p in ro.product.device ro.product.model ro.product.manufacturer ro.build.display.id \
		ro.build.version.release ro.boot.slot_suffix ro.boot.verifiedbootstate ro.boot.flash.locked \
		ro.boot.hardware ro.boot.bootloader ro.boot.veritymode ro.boot.dynamic_partitions \
		ro.boot.super_partition ro.boot.boot_devices; do
		echo "$p=$(getprop "$p" 2>/dev/null)"
	done
	echo "cmdline=$(cat /proc/cmdline 2>/dev/null)"
	echo "--- /proc/partitions ---"
	cat /proc/partitions 2>/dev/null
	echo "--- df ---"
	df -h 2>/dev/null
	echo "--- by-name ---"
	ls -l "$BYNAME" 2>/dev/null
	echo "expected_active_rom=ROM 2 (normal names = ROM 2; m2_* = Main)"
} >> "$STATE" 2>&1

ID=$(getprop ro.product.device 2>/dev/null)
MODEL=$(getprop ro.product.model 2>/dev/null)
case "$ID $MODEL" in
	*T1101*|*t1101*|*MegaPad*|*MEGAPAD*|*megapad*) ;;
	*) say "WARNING: device id/model '$ID' / '$MODEL' does not look like a T1101"
	   if [ "$FORCE" != 1 ]; then say "Refusing (set FORCE=1 to override)"; exit 2; fi ;;
esac

missing=
# With ROM 2 active, the normal names (boot_a, userdata, super) belong to ROM 2;
# Main is parked as m2_* and m2_boot.img is Main's rollback boot image.
for p in boot_a userdata super init_boot_b m2_boot m2_userdata m2_super; do
	exists "$p" || missing="$missing $p"
done
# T1101 Morpheus exposes LK/preloader with slot suffix and _raw names, not the
# bare names. Accept any known variant instead of declaring the state invalid.
has_lk=0; has_preloader=0
for p in lk lk_a lk_b; do exists "$p" && has_lk=1; done
for p in preloader preloader_raw_a preloader_raw_b preloader_a preloader_b; do
	exists "$p" && has_preloader=1
done
[ "$has_lk" = 1 ] || missing="$missing lk(or lk_a/lk_b)"
[ "$has_preloader" = 1 ] || missing="$missing preloader(or preloader_raw_*)"
if [ -n "$missing" ]; then
	MORPHEUS=0
	say "MORPHEUS STATE INCOMPLETE: missing$missing"
	say "The device may not be running ROM 2 with the Morpheus LK, or the m2_* names differ."
	# Running with Main active is expected to fail this check (Main has no m2_* names).
else
	say "Expected state present: ROM 2 active (normal names boot_a/userdata/super) + init_boot_b; Main parked as m2_* (m2_boot.img is Main's rollback image)"
fi

say "partition table (name dev size_bytes):"
for p in $(ls "$BYNAME" 2>/dev/null | sort); do
	echo "$p $(dev_of "$p") $(size_bytes "$p")" >> "$STATE"
done

say "super/m2_super metadata (lpdump + blkid; read-only):"
for p in super m2_super m2_userdata m2_metadata; do
	exists "$p" || continue
	D=$(dev_of "$p")
	{
		echo "--- $p -> $D size=$(size_bytes "$p") ---"
		if have lpdump; then
			echo "\$ lpdump $D"
			lpdump "$D" 2>&1
			echo "lpdump_rc=$?"
		else
			echo "lpdump not found"
		fi
		if have blkid; then
			echo "\$ blkid $D"
			blkid "$D" 2>&1
			echo "blkid_rc=$?"
		fi
	} >> "$STATE" 2>&1
done

HASHES=$OUT/SHA256SUMS
: > "$HASHES"
hash_dev() { # hash_dev <partition> ; full read of the block device
	local p=$1 D h
	exists "$p" || return 0
	D=$(dev_of "$p")
	h=$(sha256sum "$D" 2>>"$OUT/dd.log" | {
		read -r a b || true
		echo "$a"
	})
	if [ -n "$h" ]; then
		echo "$h  device:$p" >> "$HASHES"
		say "sha256 $p $h"
	else
		say "sha256 FAILED $p"
		FAIL=$((FAIL + 1))
	fi
}

dump_full() {
	local p=$1 D S
	exists "$p" || return 0
	D=$(dev_of "$p"); S=$(size_bytes "$p")
	if [ "$S" -le 0 ]; then say "skip $p: unknown size"; return 0; fi
	if [ "$S" -gt $((MAX_FULL_MB * 1024 * 1024)) ]; then
		say "skip full $p: $S bytes > ${MAX_FULL_MB} MiB (not dumping entire partition)"
		return 0
	fi
	say "dump $p ($S bytes)"
	if dd if="$D" of="$OUT/$p.img" bs=1M 2>>"$OUT/dd.log"; then
		(cd "$OUT" && sha256sum "$p.img" >> "$HASHES" 2>>"$OUT/dd.log") || FAIL=$((FAIL + 1))
	else
		say "FAILED dump $p"
		FAIL=$((FAIL + 1))
	fi
}

head_tail() {
	local p=$1 D S skip
	exists "$p" || return 0
	D=$(dev_of "$p"); S=$(size_bytes "$p")
	[ "$S" -gt 0 ] || return 0
	dd if="$D" of="$OUT/$p.head1M.bin" bs=4096 count=256 2>>"$OUT/dd.log" || { say "FAILED head $p"; FAIL=$((FAIL + 1)); }
	if [ "$S" -gt 1048576 ]; then
		skip=$((S / 4096 - 256))
		dd if="$D" of="$OUT/$p.tail1M.bin" bs=4096 skip="$skip" count=256 2>>"$OUT/dd.log" || { say "FAILED tail $p"; FAIL=$((FAIL + 1)); }
	fi
	say "head/tail 1 MiB saved for $p (size=$S)"
}

say "DF space before dumps: $(df -Pk /data/local/tmp 2>/dev/null | tail -n 1 || true)"
say "full dumps (critical small partitions, <= ${MAX_FULL_MB} MiB):"
for p in boot_a init_boot_a vendor_boot_a dtbo_a vbmeta_a vbmeta_system_a vbmeta_vendor_a metadata \
	m2_boot m2_init_boot m2_vendor_boot m2_dtbo m2_metadata \
	m2_vbmeta m2_vbmeta_system m2_vbmeta_vendor \
	lk lk_a lk_b preloader preloader_raw_a preloader_raw_b \
	modem tee nvram nvdata logo misc persist \
	init_boot_b vendor_boot_b boot dtbo vendor_boot; do
	dump_full "$p"
done

say "head/tail + metadata for large partitions (Main's m2_* and ROM 2's normal names):"
for p in m2_super m2_userdata super userdata; do
	head_tail "$p"
done

say "full sha256 of super and m2_super (read-only; ~9 GiB each):"
hash_dev super
hash_dev m2_super

{
	echo "---- README ----"
	echo "Stamp: $STAMP"
	echo "This backup is READ-ONLY with respect to block devices: only dd if=/dev/block/... and sha256sum /dev/block/... were used."
	echo "super (ROM 2) / m2_super (Main) are NOT fully dumped (9 GiB each): head/tail 1 MiB + lpdump/blkid in state.txt + full sha256 in SHA256SUMS."
	echo "m2_userdata (Main) and userdata (ROM 2) are NOT fully dumped: only head/tail + metadata. Main's userdata is erased when the Linux rootfs is written with Main active; back it up separately."
	echo "This backup was taken with ROM 2 active: m2_* partitions belong to Main and m2_boot.img is Main's rollback boot image. Normal names belong to ROM 2 (HyperOS) in this state."
	echo "Never restore Main from boot_a.img captured while ROM 2 is active: that is ROM 2's boot image, not Main's."
	echo "Full small-partition images are in *.img. dd stderr is in dd.log. Full log is preflight.log."
	echo "PRIVATE / SENSITIVE: this directory contains device-unique data from modem, tee, nvram, nvdata, persist and similar partitions (IMEI/MEID, radio and sensor calibration, Wi-Fi/BT MACs, serial numbers). Keep it offline and private, never commit, upload, publish or attach it to bug reports."
	echo "Before writing any partition, keep this directory off-device as well (/sdcard/Download/$NAME) in private storage."
} > "$OUT/README.txt"

say "backup finished: Morpheus=$MORPHEUS failures=$FAIL files=$(ls "$OUT" 2>/dev/null | wc -l)"
if [ "$MORPHEUS" != 1 ]; then exit 3; fi
if [ "$FAIL" -gt 0 ]; then exit 4; fi
exit 0
REMOTE_SH

if [ "$MODE" = local ]; then
	command -v getprop >/dev/null 2>&1 || { echo "not running on Android; use adb mode from a host" >&2; exit 2; }
	su -c id 2>/dev/null | grep -q 'uid=0' || { echo "root required (su -c id failed); grant root in KernelSU/Magisk" >&2; exit 3; }
	OUT="/data/local/tmp/$NAME"
	MIRROR_DST="/data/media/0/Download/$NAME"
	set +e
	su -c "FORCE=$FORCE sh -s -- $OUT $STAMP" < "$REMOTE_SCRIPT"
	rc=$?
	mirrored=0
	if su -c "test -f '$OUT/preflight.log'"; then
		# Mirror evidence for every outcome (including rc 2/3/4).
		if su -c "rm -rf '$MIRROR_DST' && mkdir -p '$MIRROR_DST' && cp -r '$OUT/.' '$MIRROR_DST/' && chown -R 1023:1023 '$MIRROR_DST' && chmod -R u+rwX,go+rX '$MIRROR_DST'"; then
			if su -c "test -f '$MIRROR_DST/preflight.log'"; then
				mirrored=1
			fi
		fi
		if [ "$mirrored" -eq 1 ]; then
			su -c "rm -rf '$OUT'" 2>/dev/null || true
		else
			echo "WARNING: could not mirror backup to /sdcard/Download/$NAME" >&2
			echo "WARNING: raw preflight output preserved on device at $OUT" >&2
		fi
	else
		# No output was produced (for example, the output directory could not be created).
		su -c "rm -rf '$OUT'" 2>/dev/null || true
		echo "WARNING: no preflight files were produced; nothing to mirror" >&2
	fi
	set -e
	if [ "$mirrored" -eq 1 ]; then
		echo "backup on device: /sdcard/Download/$NAME (rc=$rc)"
	else
		echo "backup NOT mirrored to /sdcard/Download/$NAME (rc=$rc)"
		if [ "$rc" -eq 0 ]; then rc=4; fi
	fi
	exit "$rc"
fi

chmod 700 "$LOCAL" 2>/dev/null || true
mkdir -p "$LOCAL" || { echo "cannot create host output dir $LOCAL" >&2; exit 2; }
command -v adb >/dev/null 2>&1 || { echo "adb not found; connect the device or use --local in Termux with root" >&2; exit 2; }
state=$(adb get-state 2>/dev/null || true)
[ "$state" = device ] || { echo "no adb device in 'device' state (got '${state:-none}'); connect/unlock and authorize USB debugging" >&2; exit 2; }
if ! adb shell "su -c id" 2>/dev/null | grep -q 'uid=0'; then
	echo "root is required to read block devices." >&2
	echo "Grant root to Shell/ADB in KernelSU or Magisk (or use an adb-root userdebug build), then rerun." >&2
	exit 3
fi

echo "== pushing remote preflight script =="
REMOTE_TMP=/data/local/tmp/t1101-preflight-$STAMP.sh
adb push "$REMOTE_SCRIPT" "$REMOTE_TMP" >/dev/null || { echo "failed to push preflight script to $REMOTE_TMP" >&2; exit 2; }
REMOTE_OUT=/data/local/tmp/$NAME
set +e
adb shell "su -c 'FORCE=$FORCE sh $REMOTE_TMP $REMOTE_OUT $STAMP'"
rc=$?
set -e

echo "== pulling backup to host: $LOCAL =="
pull_ok=0
PULL=$(mktemp -d "${TMPDIR:-/tmp}/t1101-pull.XXXXXX")
if adb exec-out su -c "tar -C /data/local/tmp -cf - '$NAME'" 2>/dev/null | tar -C "$PULL" -xf -; then
	if [ -d "$PULL/$NAME" ] && find "$PULL/$NAME" -type f -print -quit | grep -q .; then
		if cp -a "$PULL/$NAME/." "$LOCAL/"; then pull_ok=1; fi
	fi
fi
if [ "$pull_ok" -ne 1 ]; then
	echo "WARNING: tar pull failed; trying per-file cat" >&2
	pull_ok=1
	file_count=0
	while IFS= read -r f; do
		f=${f%$'\r'}
		[ -n "$f" ] || continue
		rel=${f#/data/local/tmp/$NAME/}
		[ "$rel" != "$f" ] || continue
		mkdir -p "$LOCAL/$(dirname "$rel")"
		if adb exec-out su -c "cat '$f'" > "$LOCAL/$rel"; then
			file_count=$((file_count + 1))
		else
			pull_ok=0
		fi
	done < <(adb shell "su -c 'find /data/local/tmp/$NAME -type f'" 2>/dev/null || true)
	if [ "$file_count" -eq 0 ]; then
		pull_ok=0
		echo "WARNING: no backup files could be pulled from the device" >&2
	fi
fi
rm -rf "$PULL"

echo "== mirroring backup to /sdcard/Download/$NAME =="
mirrored=0
if [ "$pull_ok" -eq 1 ]; then
	if adb shell "rm -rf '/sdcard/Download/$NAME' && mkdir -p '/sdcard/Download/$NAME'" && adb push "$LOCAL/." "/sdcard/Download/$NAME/" >/dev/null; then
		mirrored=1
		adb shell "ls -l '/sdcard/Download/$NAME' 2>/dev/null | head -n 40" || true
	else
		echo "WARNING: could not push to /sdcard/Download/$NAME (host copy is still in $LOCAL)" >&2
	fi
else
	echo "WARNING: skipping /sdcard/Download mirror because host pull failed" >&2
fi

if [ "$pull_ok" -eq 1 ]; then
	adb shell "su -c 'rm -rf /data/local/tmp/$NAME /data/local/tmp/t1101-preflight-$STAMP.sh'" 2>/dev/null || true
else
	echo "WARNING: raw preflight output preserved on device at /data/local/tmp/$NAME" >&2
	adb shell "su -c 'rm -f /data/local/tmp/t1101-preflight-$STAMP.sh'" 2>/dev/null || true
fi

echo "== host backup files =="
if [ "$pull_ok" -eq 1 ]; then
	ls -lh "$LOCAL"
else
	echo "Host backup FAILED: no complete pull in $LOCAL"
fi
if [ "$mirrored" -eq 1 ]; then
	echo "Device path: /sdcard/Download/$NAME"
else
	echo "Device path: NOT mirrored to /sdcard/Download/$NAME"
fi
echo "Remote rc=$rc (0 ok, 2 device-id mismatch, 3 Morpheus state incomplete, 4 dump failure)"
if [ "$rc" -eq 0 ] && { [ "$pull_ok" -ne 1 ] || [ "$mirrored" -ne 1 ]; }; then
	exit 4
fi
exit "$rc"
