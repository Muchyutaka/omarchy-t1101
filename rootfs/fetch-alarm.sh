#!/usr/bin/env bash
# Fetch and authenticate the pinned Arch Linux ARM aarch64 bootstrap archive.
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
DL=${ROOTFS_DL_DIR:-$REPO/work/rootfs/dl}
BASE=${ALARM_BASE:-https://ca.us.mirror.archlinuxarm.org/os/multi}
ARCHIVE=ArchLinuxARM-2026.08-aarch64-rootfs.tar.gz
EXPECTED_SHA256=42a4eeaa038994ffd31fa173256ef2f0ef511358eeb41b9ea1f8626391b9b319
KEY=$REPO/rootfs/keys/archlinuxarm-build-system.asc

mkdir -p "$DL"
cd "$DL"
for suffix in '' .md5 .sig; do
  file=$ARCHIVE$suffix
  if [[ ! -s $file ]]; then
    curl --fail --location --retry 4 --retry-all-errors --connect-timeout 30 \
      --output "$file" "$BASE/$file"
  fi
done

printf '%s  %s\n' "$EXPECTED_SHA256" "$ARCHIVE" | sha256sum --check --status || {
  echo "SHA-256 mismatch for $DL/$ARCHIVE" >&2
  exit 1
}
md5sum --check "$ARCHIVE.md5"

GNUPGHOME=$(mktemp -d "${TMPDIR:-/tmp}/t1101-alarm-gpg.XXXXXX")
trap 'rm -rf "$GNUPGHOME"' EXIT
chmod 0700 "$GNUPGHOME"
gpg --homedir "$GNUPGHOME" --batch --import "$KEY" >/dev/null
status=$(gpg --homedir "$GNUPGHOME" --batch --status-fd=1 --verify "$ARCHIVE.sig" "$ARCHIVE" 2>/dev/null)
awk '$2 == "VALIDSIG" && ($3 == "68B3537F39A313B3E574D06777193F152BDBE6A6" || $NF == "68B3537F39A313B3E574D06777193F152BDBE6A6") { found=1 } END { exit !found }' <<<"$status" || {
  echo "ALARM signature was not made by pinned key 68B3537F39A313B3E574D06777193F152BDBE6A6" >&2
  exit 1
}
echo "Verified $ARCHIVE (sha256=$EXPECTED_SHA256; Arch Linux ARM signing key 68B3537F39A313B3E574D06777193F152BDBE6A6)"
