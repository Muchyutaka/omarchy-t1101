#!/usr/bin/env bash
# Fetch pinned Android clang and Alpine musl headers/libs for static aarch64 helpers.
set -euo pipefail

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO=$(cd -- "$HERE/.." && pwd)
WORK=$HERE/work
CLANG_DIR=${CLANG_DIR:-$REPO/work/kernel/clang/r416183b}
CLANG_REV=6e3223f76384455acde43affde3df0ea9df66c0d
CLANG_URL=https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/$CLANG_REV/clang-r416183b.tar.gz
ALPINE_BASE=https://dl-cdn.alpinelinux.org/alpine/v3.24/main/aarch64
MUSL_APK=musl-dev-1.2.6-r3.apk
MUSL_SHA256=45afe0a9f78de3402b6b5d11f5153ed955bf59d59b45344d9c3fed9f4bbf2f66
KEYS_APK=alpine-keys-2.6-r0.apk
KEYS_SHA256=883cfeda387f655cfc2c466995036b82abd77f8f78e1b23dc70e5154bcf9cc0b

mkdir -p "$CLANG_DIR" "$WORK/alpine"
if [[ ! -x $CLANG_DIR/bin/clang ]]; then
  archive=$WORK/clang-r416183b.tar.gz
  curl --fail --location --retry 4 --retry-all-errors --connect-timeout 30 \
    --output "$archive" "$CLANG_URL"
  tar -xzf "$archive" -C "$CLANG_DIR"
fi
"$CLANG_DIR/bin/clang" --version | grep -q 'r416183b' || {
  echo "Unexpected clang version at $CLANG_DIR" >&2
  exit 1
}

cd "$WORK/alpine"
for package in "$MUSL_APK" "$KEYS_APK"; do
  [[ -s $package ]] || curl --fail --location --retry 4 --retry-all-errors \
    --connect-timeout 30 --output "$package" "$ALPINE_BASE/$package"
done
printf '%s  %s\n%s  %s\n' "$MUSL_SHA256" "$MUSL_APK" "$KEYS_SHA256" "$KEYS_APK" | sha256sum --check

rm -rf keys
mkdir -p keys
# Alpine .apk files concatenate gzip members; -i reads through their end markers.
tar --warning=no-unknown-keyword -xzif "$KEYS_APK" -C keys
KEY=keys/usr/share/apk/keys/aarch64/alpine-devel@lists.alpinelinux.org-616ae350.rsa.pub
[[ -s $KEY ]] || { echo "Missing pinned Alpine APK verification key" >&2; exit 1; }
python3 -I "$REPO/initramfs/tools/apkfetch.py" "$MUSL_APK" "$KEY" "$HERE/work/musl-sysroot"

printf 'CLANG_DIR=%s\n' "$CLANG_DIR"
echo "Connectivity compiler and authenticated musl sysroot are ready."
