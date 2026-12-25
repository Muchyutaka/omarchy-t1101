#!/bin/sh
# Ported for current T1101 layout: system_a is an erofs logical partition
# inside the `super` partition (single extent in LP metadata), mounted
# read-only via a loop device. Vendor and vendor_dlkm are mounted by
# mount-vendor.sh at boot.
set -eu
base=/opt/omarchy-tablet/video
SUPER=${SUPER:-/dev/sdc63}
SYS_OFF=${SYS_OFF:-1957691392}
SYS_SIZE=${SYS_SIZE:-1024376832}
mkdir -p "$base/android-system" "$base/runtime-apex/mnt" "$base/vcu-root/system" \
  "$base/vcu-root/vendor" "$base/vcu-root/apex/com.android.runtime"
if ! mountpoint -q "$base/android-system"; then
  L=$(losetup -f)
  losetup -r -o "$SYS_OFF" --sizelimit "$SYS_SIZE" "$L" "$SUPER"
  mount -t erofs -o ro,nodev,nosuid "$L" "$base/android-system"
fi
if [ ! -f "$base/runtime-apex/apex_payload.img" ]; then
  python3 - "$base/android-system/system/apex/com.android.runtime.apex" \
    "$base/runtime-apex/apex_payload.img" <<'PY'
import os
import sys
import zipfile
from pathlib import Path
src, dst = map(Path, sys.argv[1:3])
tmp = dst.with_name(dst.name + '.tmp')
tmp.unlink(missing_ok=True)
with zipfile.ZipFile(src) as z, tmp.open('wb') as out:
    out.write(z.read('apex_payload.img'))
os.chmod(tmp, 0o644)
os.replace(tmp, dst)
PY
fi
mountpoint -q "$base/runtime-apex/mnt" || mount -t ext4 -o ro,noload,loop "$base/runtime-apex/apex_payload.img" "$base/runtime-apex/mnt"
r=$base/vcu-root
mountpoint -q "$r/system" || mount --bind "$base/android-system/system" "$r/system"
mountpoint -q "$r/vendor" || mount --bind /vendor "$r/vendor"
mountpoint -q "$r/apex/com.android.runtime" || mount --bind "$base/runtime-apex/mnt" "$r/apex/com.android.runtime"
for mod in mtk-vcodec-common vcp gz_trusty_mod gz_irq_mod gz_ipc_mod gz_virtio_mod gz_tz_system iommu_gz trusted_mem mtk_sec_heap gz_main_mod cmdq-sec-drv mtk-vcu; do
  name=$(printf '%s' "$mod" | tr '-' '_')
  if ! test -d "/sys/module/$name"; then
    echo "LOAD $mod"
    insmod "/vendor_dlkm/lib/modules/$mod.ko"
  fi
done
test -c /dev/vcu
ls -l /dev/trusty* /dev/vcu 2>/dev/null || true
readlink /sys/bus/platform/devices/trusty/trusty:gz-main/driver
