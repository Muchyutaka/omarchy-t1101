#!/usr/bin/env bash
# Create a T1101-compatible ext4 filesystem and Android sparse image from work/rootfs/tree.
set -euo pipefail

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO=$(cd -- "$HERE/.." && pwd)
WORK=${ROOTFS_WORK_DIR:-$REPO/work/rootfs}
TREE=${ROOTFS_TREE_DIR:-$WORK/tree}
OUT=${ROOTFS_OUT_DIR:-$WORK/out}
SIZE=${ROOTFS_SIZE:-16G}
IMG2SIMG=${IMG2SIMG:-img2simg}

[[ $EUID -eq 0 ]] || { echo "make-rootfs-image.sh must run as root" >&2; exit 1; }
[[ -f $TREE/usr/lib/systemd/systemd && -f $TREE/etc/omarchy-tablet-release ]] || {
  echo "Target root tree is missing systemd or T1101 configuration: $TREE" >&2
  exit 1
}
command -v mke2fs >/dev/null
command -v e2fsck >/dev/null
command -v "$IMG2SIMG" >/dev/null
command -v findmnt >/dev/null
# mke2fs -d follows host mountpoints inside the tree. A leftover /sys bind
# would copy write-only sysfs files (e.g. .../drivers/.../bind) and fail, or
# worse bake host runtime state into the image. Refuse to continue unless the
# tree is completely detached from the builder's mount namespace.
leftover=$(findmnt -rn -o TARGET -R "$TREE" 2>/dev/null || true)
if [[ -n $leftover ]]; then
  echo "Refusing to populate image: host mounts remain under $TREE:" >&2
  printf '%s\n' "$leftover" >&2
  exit 1
fi
for pseudo in proc sys dev; do
  case $pseudo in
    proc) present=$([ -e "$TREE/proc/self" ] && echo 1 || echo 0) ;;
    sys)  present=$([ -e "$TREE/sys/bus" ] && echo 1 || echo 0) ;;
    dev)  present=$([ -c "$TREE/dev/null" ] && echo 1 || echo 0) ;;
  esac
  if [ "$present" = 1 ]; then
    echo "Refusing to populate image: host $pseudo is still visible at $TREE/$pseudo" >&2
    exit 1
  fi
done
mkdir -p "$OUT"
RAW=$OUT/omarchy-t1101-rootfs.ext4
SPARSE=$OUT/omarchy-t1101-rootfs.sparse.img
rm -f "$RAW" "$SPARSE"

# Android GKI 5.10 does not support newer ext4 orphan_file / metadata_csum_seed
# features. Preserve numeric ownership/capabilities from the root tree.
mke2fs -q -t ext4 -b 4096 -L omarchy-root -m 1 \
  -O ^orphan_file,^metadata_csum_seed \
  -E root_owner=0:0,lazy_itable_init=1,lazy_journal_init=1 \
  -d "$TREE" "$RAW" "$SIZE"
e2fsck -fn "$RAW"
"$IMG2SIMG" "$RAW" "$SPARSE"

raw_bytes=$(stat -c %s "$RAW")
sparse_bytes=$(stat -c %s "$SPARSE")
(( sparse_bytes > 0 && sparse_bytes < raw_bytes )) || {
  echo "Sparse conversion did not reduce the image: raw=$raw_bytes sparse=$sparse_bytes" >&2
  exit 1
}

{
  echo "Filesystem label: $(blkid -s LABEL -o value "$RAW")"
  echo "Filesystem type: $(blkid -s TYPE -o value "$RAW")"
  echo "Raw bytes: $raw_bytes"
  echo "Android sparse bytes: $sparse_bytes"
  echo "Rootfs format: ext4; features omit orphan_file and metadata_csum_seed"
} >"$OUT/IMAGE-METADATA.txt"
(cd "$OUT" && sha256sum omarchy-t1101-rootfs.ext4 omarchy-t1101-rootfs.sparse.img IMAGE-METADATA.txt > SHA256SUMS)
ls -lh "$RAW" "$SPARSE" "$OUT/IMAGE-METADATA.txt" "$OUT/SHA256SUMS"
