#!/bin/bash
set -euo pipefail
TAB=${TABLET_ADDRESS:-172.16.42.1}
KEY=${TABLET_SSH_KEY:-$HOME/.ssh/omarchy-tablet_ed25519}
KNOWN=${TABLET_KNOWN_HOSTS:-$HOME/.ssh/omarchy-tablet_known_hosts}
OUT=${1:-$HOME/t1101-preflight-$(date +%Y%m%d-%H%M%S)}
mkdir -p "$OUT"; chmod 700 "$OUT"
ssh -o BatchMode=yes -o ConnectTimeout=10 -o HostKeyAlias=172.16.42.1 -i "$KEY" -o UserKnownHostsFile="$KNOWN" root@$TAB 'set -e
# Abort if Main is not currently the Linux target in Morpheus state
for p in m2_boot m2_userdata init_boot_b m2_super; do
 u=$(grep -lx "PARTNAME=$p" /sys/class/block/*/uevent 2>/dev/null | head -n1); [ -n "$u" ] || { echo "missing $p" >&2; exit 2; }
 echo "$p $(basename $(dirname $u)) $(cat /sys/class/block/$(basename $(dirname $u))/size)"
done
# Read-only dump of the requested safety set
for p in m2_boot m2_init_boot m2_vendor_boot m2_dtbo m2_metadata m2_vbmeta m2_vbmeta_system m2_vbmeta_vendor m2_super m2_userdata init_boot_b lk preloader nvram nvdata persist misc; do
 u=$(grep -lx "PARTNAME=$p" /sys/class/block/*/uevent 2>/dev/null | head -n1) || continue
 n=$(basename $(dirname $u)); dd if=/dev/$n bs=1M status=none | sha256sum | sed "s/-/$p/"
done' > "$OUT/live-preflight.txt"
cat "$OUT/live-preflight.txt"
echo "Preflight evidence: $OUT/live-preflight.txt"
