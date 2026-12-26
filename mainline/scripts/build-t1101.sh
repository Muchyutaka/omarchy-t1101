#!/bin/bash
# SPDX-License-Identifier: GPL-2.0
# Build the T1101 mainline kernel (milestone 1) from Linux 7.3.3.
#
#   mainline/scripts/build-t1101.sh [dtbs|image|boot]
#
# dtbs   apply the MT6789 SoC series + board DTS and compile mt6789-t1101.dtb
# image  build Image.gz with the embedded T1101 DTB and the minimal initramfs
# boot   image + Android boot v4 image (work/mainline/out/boot-mainline.img)
#
# Overridable environment: WORK KSRC TARBALL PATCHES CONFIG OUT INITRAMFS_SRC
# CROSS JOBS KR. Nothing here writes to the tablet.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
MAINLINE=$(cd "$HERE/.." && pwd)
REPO=$(cd "$MAINLINE/.." && pwd)
TARGET=${1:-dtbs}

VER=7.3.3
WORK=${WORK:-$REPO/work/mainline}
KSRC=${KSRC:-$WORK/linux-7.3.3}
TARBALL=${TARBALL:-$WORK/linux-$VER.tar.xz}
PATCHES=${PATCHES:-$MAINLINE/reference/q25/patches/mt6789-soc}
CONFIG=${CONFIG:-$MAINLINE/reference/q25/config/config-mt6789-mainline-7.3.aarch64}
DTS_SRC=$MAINLINE/dts/mt6789-t1101.dts
DTSI_SRC=$MAINLINE/dts/mt6789.dtsi
LOCAL_PATCH=$MAINLINE/patches/0001-arm64-embed-mt6789-t1101-dtb-in-head.S.patch
INITRAMFS_SCRIPT=${INITRAMFS_SRC:-$MAINLINE/initramfs/t1101-init}
INITRAMFS_DIR=$WORK/initramfs/root
BUSYBOX_APK=${BUSYBOX_APK:-$WORK/initramfs/busybox-static-1.37.0-r35.apk}
BUSYBOX_SHA256=dccb891593802ade9f50584c5f88f1e7f3899e34bb13b4c5d9c56ee37441b0f8
OUT=${OUT:-$WORK/out}
DTB=arch/arm64/boot/dts/mediatek/mt6789-t1101.dtb
DTB_TARGET=mediatek/mt6789-t1101.dtb
JOBS=${JOBS:-$(nproc)}
KR=${KR:-7.3.3-t1101}

case "$TARGET" in
dtbs|image|boot) ;;
*) echo "usage: $0 [dtbs|image|boot]" >&2; exit 2 ;;
esac

if [ -n "${CROSS:-}" ]; then
	MAKE_TOOL=(ARCH=arm64 CROSS_COMPILE="$CROSS")
elif command -v aarch64-linux-gnu-gcc >/dev/null 2>&1; then
	MAKE_TOOL=(ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-)
elif command -v clang >/dev/null 2>&1 && command -v ld.lld >/dev/null 2>&1; then
	MAKE_TOOL=(ARCH=arm64 LLVM=1 LLVM_IAS=1)
elif command -v clang >/dev/null 2>&1 &&
     [ -x /opt/intel/oneapi/compiler/2026.3/bin/compiler/ld.lld ]; then
	export PATH=/opt/intel/oneapi/compiler/2026.3/bin/compiler:$PATH
	MAKE_TOOL=(ARCH=arm64 LLVM=1 LLVM_IAS=1)
else
	echo "error: need aarch64-linux-gnu-gcc or clang + ld.lld" >&2
	exit 1
fi

mk() { make -C "$KSRC" "${MAKE_TOOL[@]}" "$@"; }

prepare_tree() {
	if [ ! -f "$KSRC/Makefile" ]; then
		mkdir -p "$WORK"
		if [ ! -f "$TARBALL" ]; then
			curl -fL --retry 3 -o "$TARBALL" \
				"https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$VER.tar.xz"
		fi
		local tmp
		tmp=$(mktemp -d "$WORK/.extract.XXXXXX")
		tar -xf "$TARBALL" -C "$tmp"
		mv "$tmp/linux-$VER" "$KSRC"
		rmdir "$tmp"
	fi

	[ -f "$KSRC/.t1101-prepared" ] && return 0
	(
		cd "$KSRC"
		for p in "$PATCHES"/00{01..23}-*.patch; do
			[ -e "$p" ] || { echo "missing patch: $p" >&2; exit 1; }
			echo "== $(basename "$p")"
			patch -Np1 --quiet -i "$p"
		done
		# Generic 7.3 fixes; 0024/0028/0032 are Q25-board only. Some
		# generic fixes (0025/0029/...) modify code added by 0024, so
		# skip them cleanly instead of failing the build (itel does the
		# same in tools/build-s666ln.sh).
		for n in 0025 0026 0027 0029 0030 0031 0033 0034 0035; do
			p=$(ls "$PATCHES"/$n-*.patch 2>/dev/null | head -n1 || true)
			[ -n "$p" ] || { echo "missing patch: $n" >&2; exit 1; }
			echo "== $(basename "$p")"
			if ! patch -Np1 --quiet -i "$p" 2>/dev/null; then
				echo "   skipped $(basename "$p") (needs 0024 context)"
				find . -name '*.rej' -delete
			fi
		done
		echo "== $(basename "$LOCAL_PATCH")"
		patch -Np1 --quiet -i "$LOCAL_PATCH"
		for p in "$MAINLINE"/patches/0002-*.patch; do
			[ -e "$p" ] || continue
			echo "== $(basename "$p")"
			patch -Np1 --quiet -i "$p"
		done
		: > .t1101-prepared
	)
}

sync_board() {
	local mkfile=$KSRC/arch/arm64/boot/dts/mediatek/Makefile
	cp "$DTS_SRC" "$KSRC/arch/arm64/boot/dts/mediatek/mt6789-t1101.dts"
	cp "$DTSI_SRC" "$KSRC/arch/arm64/boot/dts/mediatek/mt6789.dtsi"
	grep -q 'mt6789-t1101.dtb' "$mkfile" ||
		echo 'dtb-$(CONFIG_ARCH_MEDIATEK) += mt6789-t1101.dtb' >> "$mkfile"
	if ! grep -q '__t1101_dtb_start' "$KSRC/arch/arm64/kernel/head.S"; then
		(cd "$KSRC" && patch -Np1 --quiet -i "$LOCAL_PATCH")
	fi
}

prepare_config() {
	cp "$CONFIG" "$KSRC/.config"
	"$KSRC/scripts/config" --file "$KSRC/.config" \
		--set-str LOCALVERSION "-t1101" \
		--set-str INITRAMFS_SOURCE "$INITRAMFS_DIR" \
		-d DEBUG_INFO -d GDB_SCRIPTS \
		-e BLK_DEV_INITRD -e RD_GZIP -e INITRAMFS_COMPRESSION_GZIP \
		-e ARCH_MEDIATEK -e COMMON_CLK_MT6789 -e PINCTRL_MT6789 \
		-e MTK_PMIC_WRAP -e REGULATOR_MT6358 \
		-e SCSI_UFS_MEDIATEK -e PHY_MTK_UFS \
		-e USB_MUSB_HDRC -e USB_MUSB_MEDIATEK -e USB_MUSB_DUAL_ROLE \
		-e USB_GADGET -e USB_CONFIGFS -e USB_CONFIGFS_NCM -e USB_CONFIGFS_ACM \
		-e USB_F_NCM -e USB_F_ACM -e USB_LIBCOMPOSITE \
		-e MEDIATEK_WATCHDOG -e PSTORE -e PSTORE_RAM \
		-e PSTORE_CONSOLE -e PSTORE_PMSG -e EXT4_FS -e SIMPLE_FRAMEBUFFER
	mk olddefconfig >/dev/null
}

prepare_initramfs() {
	local ext=$WORK/initramfs/busybox-pkg
	local busybox=$ext/bin/busybox.static
	if [ ! -x "$busybox" ]; then
		mkdir -p "$ext"
		if [ ! -f "$BUSYBOX_APK" ]; then
			curl -fsSL --retry 3 -o "$BUSYBOX_APK" \
				https://dl-cdn.alpinelinux.org/alpine/v3.24/main/aarch64/busybox-static-1.37.0-r35.apk
		fi
		echo "$BUSYBOX_SHA256  $BUSYBOX_APK" | sha256sum -c -
		tar --warning=no-unknown-keyword -xzf "$BUSYBOX_APK" -C "$ext" bin/busybox.static
	fi
	[ -x "$busybox" ] || { echo "missing static busybox: $busybox" >&2; exit 1; }

	rm -rf "$INITRAMFS_DIR"
	mkdir -p "$INITRAMFS_DIR/t1101/bin" "$INITRAMFS_DIR/t1101/sbin" \
		"$INITRAMFS_DIR/proc" "$INITRAMFS_DIR/sys" "$INITRAMFS_DIR/dev" \
		"$INITRAMFS_DIR/run" "$INITRAMFS_DIR/newroot" "$INITRAMFS_DIR/tmp"
	install -m 0755 "$busybox" "$INITRAMFS_DIR/t1101/bin/busybox"
	install -m 0755 "$INITRAMFS_SCRIPT" "$INITRAMFS_DIR/t1101-init"
	# Symlinks in the staging dir are recorded by gen_init_cpio as symlinks.
	for a in sh ls cat echo sleep grep sed mount umount mkdir mknod \
	         switch_root dmesg blkid tr cut head tail sync poweroff reboot \
	         insmod modprobe ip ifconfig udhcpc find awk printf readlink \
	         basename dirname chmod cp mv rm ln touch wc uname free date nc \
	         mountpoint; do
		ln -sf busybox "$INITRAMFS_DIR/t1101/bin/$a"
		[ "$a" = sh ] || ln -sf busybox "$INITRAMFS_DIR/t1101/sbin/$a"
	done
}

build_dtb() {
	prepare_config
	sync_board
	mk "$DTB_TARGET"
	mkdir -p "$OUT"
	cp "$KSRC/$DTB" "$OUT/mt6789-t1101.dtb"
	grep -q 't1101-m1' "$OUT/mt6789-t1101.dtb" || {
		echo "DTB marker t1101-m1 missing" >&2; exit 1; }
	(cd "$OUT" && sha256sum mt6789-t1101.dtb > SHA256SUMS)
	ls -l "$OUT/mt6789-t1101.dtb"
}

build_image() {
	prepare_initramfs
	prepare_config
	sync_board
	mk "$DTB_TARGET"
	# head.S .incbin's the DTB: force a fresh head.o/vmlinux/Image.gz.
	rm -f "$KSRC/arch/arm64/kernel/head.o" "$KSRC/vmlinux" \
	      "$KSRC/arch/arm64/boot/Image" "$KSRC/arch/arm64/boot/Image.gz"
	mk KERNELRELEASE="$KR" Image.gz
	local ip="$KSRC/arch/arm64/boot/Image.gz"
	grep -q 't1101-m1' "$KSRC/$DTB" || {
		echo "embedded DTB marker missing from $KSRC/$DTB" >&2; exit 1
	}
	mkdir -p "$OUT"
	cp "$ip" "$OUT/Image.gz"
	cp "$KSRC/$DTB" "$OUT/mt6789-t1101.dtb"
	cp "$KSRC/.config" "$OUT/config"
	(cd "$OUT" && sha256sum Image.gz mt6789-t1101.dtb config > SHA256SUMS)
	ls -l "$OUT/Image.gz" "$OUT/mt6789-t1101.dtb"
}

build_boot() {
	build_image
	local mkbin
	if command -v mkbootimg >/dev/null 2>&1; then
		mkbin=(mkbootimg)
	elif [ -f "$REPO/work/mkbootimg/mkbootimg.py" ]; then
		mkbin=(python3 -I "$REPO/work/mkbootimg/mkbootimg.py")
	else
		echo "error: mkbootimg not found" >&2; exit 1
	fi
	"${mkbin[@]}" --header_version 4 --os_version 12.0.0 --os_patch_level 2025-09 \
		--kernel "$OUT/Image.gz" --cmdline '' --output "$OUT/boot-mainline.img"
	[ "$(stat -c %s "$OUT/boot-mainline.img")" -le $((64 * 1024 * 1024)) ] || {
		echo "boot image larger than 64 MiB boot_a" >&2; exit 1; }
	(cd "$OUT" && sha256sum boot-mainline.img >> SHA256SUMS)
	ls -l "$OUT/boot-mainline.img"
}

echo "kernel tree: $KSRC"
echo "toolchain: ${MAKE_TOOL[*]}"
prepare_tree
case "$TARGET" in
dtbs)  build_dtb ;;
image) build_image ;;
boot)  build_boot ;;
esac
