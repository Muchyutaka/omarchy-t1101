#!/usr/bin/env bash
# Offline verification of the T1101 rootfs CI artifact. Does not mount or write
# the image: uses sha256sum, dumpe2fs, blkid, simg2img and read-only debugfs.
set -uo pipefail

ART=${1:?usage: verify-artifact.sh <artifact-dir>}
ART=$(cd -- "$ART" && pwd)
WORK=${VERIFY_WORK_DIR:-/tmp/opencode/rootfs-verify}
RAW=$WORK/rootfs.ext4
mkdir -p "$WORK"

fail=0
check() { # description, 0=pass / nonzero=fail
  if [ "$2" -eq 0 ]; then printf 'PASS %s\n' "$1"; else printf 'FAIL %s\n' "$1"; fail=1; fi
}
grep_check() { # description, ERE pattern, file
  if grep -qE -- "$2" "$3"; then check "$1" 0; else check "$1" 1; fi
}
need() { command -v "$1" >/dev/null || { echo "Missing tool: $1" >&2; exit 1; }; }
for t in sha256sum simg2img dumpe2fs blkid debugfs python3; do need "$t"; done

echo "=== Artifact files ==="
ls -lh "$ART"
if [ -s "$ART/SHA256SUMS" ]; then check "SHA256SUMS present" 0; else check "SHA256SUMS present" 1; fi
(cd "$ART" && sha256sum -c SHA256SUMS) || fail=1

grep_check "IMAGE-METADATA label" 'Filesystem label: omarchy-root' "$ART/IMAGE-METADATA.txt"
grep_check "IMAGE-METADATA type" 'Filesystem type: ext4' "$ART/IMAGE-METADATA.txt"
grep_check "Omarchy package recorded" '^omarchy [0-9]' "$ART/omarchy-versions.txt"
grep_check "Omarchy settings recorded" '^omarchy-settings [0-9]' "$ART/omarchy-versions.txt"
for p in neovim dotnet-runtime-bin hyprland greetd; do
  grep_check "package manifest has $p" "$p" "$ART/omarchy-packages.txt"
done

SPARSE=$ART/omarchy-t1101-rootfs.sparse.img
[ -s "$SPARSE" ] || { echo "missing sparse image" >&2; exit 1; }
echo "=== Converting sparse image (read-only source) ==="
simg2img "$SPARSE" "$RAW"
s=$(stat -c %s "$SPARSE"); r=$(stat -c %s "$RAW")
if [ "$s" -lt "$r" ]; then check "sparse is smaller than raw" 0; else check "sparse is smaller than raw" 1; fi
label=$(blkid -s LABEL -o value "$RAW")
if [ "$label" = omarchy-root ]; then check "ext4 label omarchy-root" 0; else check "ext4 label omarchy-root" 1; fi
type=$(blkid -s TYPE -o value "$RAW")
if [ "$type" = ext4 ]; then check "filesystem type ext4" 0; else check "filesystem type ext4" 1; fi
features=$(dumpe2fs -h "$RAW" 2>/dev/null | grep '^Filesystem features:')
if echo "$features" | grep -qw orphan_file; then check "no orphan_file" 1; else check "no orphan_file" 0; fi
if echo "$features" | grep -qw metadata_csum_seed; then check "no metadata_csum_seed" 1; else check "no metadata_csum_seed" 0; fi

echo "=== Image contents (debugfs, read-only) ==="
dbg() { debugfs -R "$1" "$RAW" 2>/dev/null; }
exists() {
  local o
  o=$(dbg "stat /$1") || return 1
  echo "$o" | grep -qi 'not found' && return 1
  [ -n "$o" ]
}
cat_file() { # path, output file
  dbg "cat /$1" >"$2" 2>/dev/null || :
  [ -s "$2" ]
}
for p in \
  usr/lib/systemd/systemd etc/omarchy-tablet-release etc/locale.conf etc/hostname \
  etc/ssh/sshd_config.d/10-omarchy-tablet.conf \
  var/lib/omarchy/image/target var/lib/omarchy/image/pacman-keyring \
  var/lib/omarchy-tablet/packages.txt home/hypr/.config/omarchy/shell.json \
  etc/systemd/system/omarchy-hw.service etc/systemd/system/omarchy-usb-gadget.service \
  etc/systemd/system/omarchy-provision-hardware.service \
  opt/omarchy-tablet/gpu/drm-no-cursor.so opt/omarchy-tablet/gpu/gl-finish.so \
  opt/omarchy-tablet/gpu/compositor.env opt/omarchy-tablet/gpu/enabled \
  opt/omarchy-tablet/gpu/panvk-fourfect/share/vulkan/icd.d/panfrost_icd.aarch64.json \
  opt/omarchy-tablet/power-vol-screenshot.py \
  opt/omarchy-tablet/perf/tablet-touch-boost \
  opt/omarchy-tablet/video/runtime/supervisor.py \
  opt/omarchy-tablet/video/runtime/browser-access.py \
  opt/omarchy-tablet/video/runtime/native-arm-policy.py \
  opt/omarchy-tablet/video/runtime/runtime-inner.sh \
  opt/omarchy-tablet/video/runtime/ld.config.txt \
  opt/omarchy-tablet/video/ensure-runtime.sh opt/omarchy-tablet/video/prepare-trial.sh \
  opt/omarchy-tablet/video/guard-mmap-module.py \
  opt/omarchy-tablet/video/browser-enabled \
  opt/omarchy-tablet/video/youtube-h264/codec.js \
  opt/omarchy-tablet/video/youtube-h264/manifest.json \
  opt/omarchy-tablet/video/src/mt6789-v4l2-bridge.c \
  etc/systemd/system/omarchy-tablet-vcu.service \
  etc/udev/rules.d/71-omarchy-tablet-vcu-root-only.rules \
  etc/systemd/system/tablet-touch-boost.service \
  etc/systemd/system/omarchy-tablet-screenshot-key.service; do
  if exists "$p"; then check "exists $p" 0; else check "exists $p" 1; fi
done
for p in etc/pacman.d/gnupg etc/ssh/ssh_host_ed25519_key etc/ssh/ssh_host_rsa_key \
  home/hypr/.local/state/omarchy/next-boot/omarchy-install-chromium-system-title-bar; do
  if exists "$p"; then check "absent $p" 1; else check "absent $p" 0; fi
done

if cat_file var/lib/omarchy/image/target "$WORK/target"; then check "read target manifest" 0; else check "read target manifest" 1; fi
grep_check "target format=1" 'format=1' "$WORK/target"
grep_check "target platform=aarch64" 'platform=aarch64' "$WORK/target"
dbg 'cat /var/lib/omarchy/image/pacman-keyring' >"$WORK/pacman-keyring" 2>/dev/null || :
if [ ! -s "$WORK/pacman-keyring" ]; then check "pacman-keyring request empty" 0; else check "pacman-keyring request empty" 1; fi

if cat_file etc/hostname "$WORK/hostname"; then grep_check "hostname omarchy-tablet" 'omarchy-tablet' "$WORK/hostname"; else check "hostname omarchy-tablet" 1; fi
if cat_file etc/locale.conf "$WORK/locale.conf"; then grep_check "locale en_US.UTF-8" 'LANG=en_US.UTF-8' "$WORK/locale.conf"; else check "locale en_US.UTF-8" 1; fi

if cat_file home/hypr/.config/omarchy/shell.json "$WORK/shell.json"; then
  if python3 - "$WORK/shell.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
assert d.get('version') == 1, d.get('version')
assert d.get('idle') == {'screensaver': 0, 'lock': 0}, d.get('idle')
PY
  then check "shell.json v1, idle disabled" 0; else check "shell.json v1, idle disabled" 1; fi
else
  check "shell.json v1, idle disabled" 1
fi

if cat_file etc/passwd "$WORK/passwd"; then
  for u in root alarm hypr; do grep_check "user $u present" "^$u:" "$WORK/passwd"; done
else
  for u in root alarm hypr; do check "user $u present" 1; done
fi
if cat_file etc/shadow "$WORK/shadow"; then
  grep_check "user alarm password locked" '^alarm:!' "$WORK/shadow"
  grep_check "user root has a password" '^root:\$' "$WORK/shadow"
  grep_check "user hypr has a password" '^hypr:\$' "$WORK/shadow"
else
  for u in root alarm hypr; do check "user $u password check" 1; done
fi
if cat_file etc/ssh/sshd_config.d/10-omarchy-tablet.conf "$WORK/sshd.conf"; then
  grep_check "sshd root password login enabled" '^PermitRootLogin yes' "$WORK/sshd.conf"
  grep_check "sshd password auth enabled" '^PasswordAuthentication yes' "$WORK/sshd.conf"
else
  check "sshd password config" 1
fi

stat_out=$(dbg 'stat /home/hypr' | tr '\n' ' ')
echo "$stat_out" | grep -qE 'User: +1001 +Group: +1001'; check "home/hypr owner 1001" $?
stat_out=$(dbg 'stat /etc/pacman.d' | tr '\n' ' ')
echo "$stat_out" | grep -qE 'User: +0 +Group: +0'; check "/etc/pacman.d owner 0" $?

if cat_file etc/omarchy-tablet-release "$WORK/release"; then
  grep_check "release marker" '^Omarchy [0-9][^ ]* / TECNO T1101$' "$WORK/release"
else
  check "release marker" 1
fi

echo "=== Result ==="
if [ "$fail" -eq 0 ]; then echo "ALL CHECKS PASSED"; else echo "SOME CHECKS FAILED"; fi
exit "$fail"
