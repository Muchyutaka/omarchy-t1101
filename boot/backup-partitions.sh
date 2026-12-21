#!/usr/bin/env bash
# This IPlay-era helper is intentionally disabled for the T1101/Morpheus port.
set -euo pipefail
cat >&2 <<'EOF'
boot/backup-partitions.sh is not a T1101 backup procedure. It was written for
an already-running IPlay-based Linux installation and its partition names.

For T1101, run boot/preflight-and-backup.sh from ROM2/Android before any write.
It collects live Morpheus partition names, sizes, hashes, and the required
small-partition backups. Keep its output off-device and review it first.
EOF
exit 2
