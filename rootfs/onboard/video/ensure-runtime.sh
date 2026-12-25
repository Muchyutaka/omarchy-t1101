#!/bin/sh
# Provision the native MediaTek VCU video runtime on the target tablet.
# Builds the small open-source helpers from installed sources and stages the
# guarded decoder module from the stock vendor module. Idempotent; runs as a
# systemd ExecStartPre before prepare-trial.sh/supervisor.py.
set -eu
base=/opt/omarchy-tablet/video
src=$base/src
cc=${CC:-cc}

mkdir -p "$base/runtime" "$base/probes" "$base/lib" "$base/modules" \
  "$base/youtube-h264" "$base/runtime-apex/mnt"

# The stock 32-bit Bionic VCU daemon must run natively; a qemu-arm binfmt
# handler would intercept it. Install the narrow override once if still active.
if ! "$base/runtime/native-arm-policy.py" --check >/dev/null 2>&1; then
  "$base/runtime/native-arm-policy.py" --install
fi

[ -x "$base/probes/v4l2-query" ] || \
  "$cc" -O2 -Wall -Wextra -Werror "$src/v4l2-query.c" \
    -o "$base/probes/v4l2-query"
[ -x "$base/probes/check-memory-guard" ] || \
  "$cc" -O2 -Wall -Wextra -Werror "$src/check-memory-guard.c" \
    -o "$base/probes/check-memory-guard"
[ -f "$base/lib/mt6789-v4l2-bridge.so" ] || \
  "$cc" -O2 -fPIC -shared -Wall -Wextra -Werror -I"$src" \
    "$src/mt6789-v4l2-bridge.c" "$src/m21s-convert.c" "$src/m21s-argb.c" \
    -ldl -lpthread -lyuv -o "$base/lib/mt6789-v4l2-bridge.so"

guarded="$base/modules/mtk-vcodec-dec-v1-dmabuf-only.ko"
if [ ! -f "$guarded" ]; then
  stock=/vendor_dlkm/lib/modules/mtk-vcodec-dec-v1.ko
  [ -f "$stock" ] || { echo "missing stock decoder module: $stock" >&2; exit 1; }
  "$base/guard-mmap-module.py" stage "$stock" "$guarded"
  "$base/guard-mmap-module.py" verify "$stock" "$guarded"
fi
