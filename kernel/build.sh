#!/bin/bash
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
WORK=${WORK:-$REPO/work/kernel}
SRC=${SRC:-$WORK/src}
CLANG=${CLANG:-$WORK/clang/r416183b}
O=$WORK/out CI=$WORK/ci DIST=$WORK/dist
INITRAMFS=${INITRAMFS:-$REPO/work/initramfs/out/initramfs-builtin.cpio}
JOBS=${JOBS:-$(nproc)}
COMMON_REV=f82f7360927ec011a4510c0e503d1aafd6d10df9
CLANG_REV=6e3223f76384455acde43affde3df0ea9df66c0d
CLANG_URL=https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/$CLANG_REV/clang-r416183b.tar.gz
CI_URL=https://ci.android.com/builds/submitted/14119954/kernel_aarch64/latest/raw
SCMVERSION=-android12-9-00014-gf82f7360927e
STOCK_CONFIG=${STOCK_CONFIG:-$HERE/stock.config}
CI_SUMS="e7aafdb6a16db1b6ace3b09f673315deafeccf47064404d6ef4045ffc56e766e  abi_symbollist
c810f9d5c9547780c60b9c9d5bbbd58baf841bf5190aadad4adbbd38c926a0ca  vmlinux.symvers
613741de45721f4e8e27eeb02f7b1cac8e5e5e938fc1f5f5495e43f9c2715fbb  Image"
setup_env() {
 export PATH=$CLANG/bin:$PATH TZ=UTC LC_ALL=C ARCH=arm64
 export SOURCE_DATE_EPOCH=$(git -C "$SRC" log -1 --pretty=%ct)
 export KBUILD_BUILD_TIMESTAMP="Wed Sep 17 09:13:52 UTC 2025"
 export KBUILD_BUILD_HOST=build-host KBUILD_BUILD_USER=build-user KBUILD_BUILD_VERSION=1
 export BUILD_NUMBER=14119954 KCFLAGS="-D__ANDROID_COMMON_KERNEL__"
 TOOL_ARGS=(LLVM=1 LLVM_IAS=1 DEPMOD=depmod DTC=dtc CROSS_COMPILE=aarch64-linux-gnu-)
}
mk(){ make -C "$SRC" O="$O" "${TOOL_ARGS[@]}" "$@"; }
step_fetch(){
 mkdir -p "$WORK" "$CI"
 if [ ! -e "$SRC/Makefile" ]; then
  git init -q "$SRC"; git -C "$SRC" remote add origin https://android.googlesource.com/kernel/common
  git -C "$SRC" fetch --depth 1 origin "$COMMON_REV"; git -C "$SRC" checkout -q FETCH_HEAD
 fi
 [ "$(git -C "$SRC" rev-parse HEAD)" = "$COMMON_REV" ] || { echo 'wrong common revision' >&2; exit 1; }
 printf '%s' "$SCMVERSION" > "$SRC/.scmversion"
 if [ ! -x "$CLANG/bin/clang" ]; then
  mkdir -p "$CLANG"; curl -fL "$CLANG_URL" -o "$WORK/clang-r416183b.tar.gz"
  tar -xzf "$WORK/clang-r416183b.tar.gz" -C "$CLANG"
 fi
 "$CLANG/bin/clang" --version | grep -q 'r416183b' || { echo 'wrong clang' >&2; exit 1; }
 for f in vmlinux.symvers abi_symbollist Image; do [ -s "$CI/$f" ] || curl -fL "$CI_URL/$f" -o "$CI/$f"; done
 (cd "$CI" && printf '%s\n' "$CI_SUMS" | sha256sum -c -)
}
step_config(){
 setup_env; mkdir -p "$O"; [ -f "$INITRAMFS" ] || { echo "missing $INITRAMFS" >&2; exit 1; }
 python3 -I "$HERE/symbollist.py" "$SRC" > "$WORK/abi_symbollist.raw"
 python3 -I "$HERE/symbollist.py" --file "$CI/abi_symbollist" | cmp - "$WORK/abi_symbollist.raw"
 if [ -s "$STOCK_CONFIG" ]; then cp "$STOCK_CONFIG" "$O/.config"; else mk gki_defconfig >/dev/null; fi
 cp "$O/.config" "$WORK/stock-config"
 if [ -s "$HERE/omarchy-t1101.config" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
   case "$line" in ''|'#'*) continue;; esac
   key=${line%%=*}; val=${line#*=}; key=${key#CONFIG_}
   case "$val" in
    y) "$SRC/scripts/config" --file "$O/.config" -e "$key" ;;
    m) "$SRC/scripts/config" --file "$O/.config" -m "$key" ;;
    n) "$SRC/scripts/config" --file "$O/.config" -d "$key" ;;
    '"'*) v=${val#\"}; v=${v%\"}; "$SRC/scripts/config" --file "$O/.config" --set-str "$key" "$v" ;;
    *) "$SRC/scripts/config" --file "$O/.config" --set-val "$key" "$val" ;;
   esac
  done < "$HERE/omarchy-t1101.config"
 fi
 cmdline=$(sed -n 's/^CONFIG_CMDLINE="\(.*\)"$/\1/p' "$WORK/stock-config")
 # Build-resource reduction: disable only DWARF debug info, which is ABI-neutral and the
 # main memory cost of the stock LTO_FULL link on a 16 GB GitHub-hosted runner.
 # KASAN (KASAN_HW_TAGS) MUST stay enabled: turning it off changes CRCs of 16 exported
 # slab/memcg symbols (kmem_cache_*, kmalloc_caches, mem_cgroup_*, ...), breaking exact
 # stock ABI. Full LTO + CFI also stay on exactly as in stock.
 "$SRC/scripts/config" --file "$O/.config" \
  -d DEBUG_INFO -d GDB_SCRIPTS \
  -e INITRAMFS_COMPRESSION_GZIP -d INITRAMFS_COMPRESSION_NONE \
  --set-str UNUSED_KSYMS_WHITELIST "$WORK/abi_symbollist.raw" \
  --set-str INITRAMFS_SOURCE "$(readlink -f "$INITRAMFS")" \
  --set-str CMDLINE "$cmdline rdinit=/linuxinit console=tty0 loglevel=7"
 mk olddefconfig >/dev/null
 for c in INITRAMFS_SOURCE CMDLINE UNUSED_KSYMS_WHITELIST; do grep -q "^CONFIG_$c=" "$O/.config" || { echo "missing CONFIG_$c" >&2; exit 1; }; done
 grep -q '^CONFIG_KASAN=y$' "$O/.config" || { echo 'KASAN was disabled (changes stock ABI)' >&2; exit 1; }
 grep -q '^CONFIG_LTO_CLANG_FULL=y$' "$O/.config" || { echo 'full LTO was disabled' >&2; exit 1; }
 grep -q '^# CONFIG_DEBUG_INFO is not set$' "$O/.config" || { echo 'DEBUG_INFO still enabled' >&2; exit 1; }
 grep -q '^CONFIG_INITRAMFS_COMPRESSION_GZIP=y$' "$O/.config" || { echo 'initramfs compression is not GZIP' >&2; exit 1; }
 grep -q 'rdinit=/linuxinit' "$O/.config" || { echo 'cmdline missing rdinit=/linuxinit' >&2; exit 1; }
 echo "config ok: $(grep -c . "$O/.config") lines; DEBUG_INFO off, KASAN/LTO_FULL/CFI on; initramfs=$(readlink -f "$INITRAMFS")"
}
step_build(){
 setup_env
 rm -f "$O/usr/initramfs_data.o" "$O/usr/initramfs_inc_data"
 mkdir -p "$WORK"
 ( while :; do sleep 30; printf 'build heartbeat %s: %s\n' "$(date -u +%H:%M:%S)" "$(tail -n 1 "$WORK/build.log" 2>/dev/null)"; done ) &
 local mon=$!
 if mk -j"$JOBS" Image > "$WORK/build.log" 2>&1; then rc=0; else rc=$?; fi
 kill "$mon" 2>/dev/null || true; wait "$mon" 2>/dev/null || true
 if [ "$rc" -ne 0 ]; then tail -n 80 "$WORK/build.log"; exit "$rc"; fi
 echo "Image built: $(stat -c %s "$O/arch/arm64/boot/Image") bytes"
}
step_verify(){
 setup_env
 local s="$O/arch/arm64/boot/Image"
 strings "$s" | grep -m1 '^Linux version 5' | grep -q '5.10.237-android12-9-00014-gf82f7360927e-ab14119954' || { echo "kernel version mismatch: $(strings "$s" | grep -m1 '^Linux version 5')" >&2; exit 1; }
 python3 -I "$HERE/abicmp.py" "$CI/vmlinux.symvers" "$O/vmlinux.symvers" "$HERE/abi-exceptions.txt" | tee "$WORK/abi-compare.txt"
}
step_dist(){
 mkdir -p "$DIST"
 cp "$O/arch/arm64/boot/Image" "$DIST/Image"
 gzip -9 -n -c "$O/arch/arm64/boot/Image" > "$DIST/Image.gz"
 cp "$O/vmlinux.symvers" "$O/System.map" "$DIST/"
 cp "$O/.config" "$DIST/config"
 diff -u "$WORK/stock-config" "$O/.config" > "$DIST/config-vs-stock.diff" || true
 rm -f "$DIST/SHA256SUMS"
 (cd "$DIST" && sha256sum * > SHA256SUMS)
}
steps=("$@"); [ ${#steps[@]} -gt 0 ] || steps=(fetch config build verify dist)
for s in "${steps[@]}"; do echo "=== $s"; case $s in fetch|config|build|verify|dist) step_$s;; *) exit 2;; esac; done
