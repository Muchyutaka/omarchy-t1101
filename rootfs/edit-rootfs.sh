#!/usr/bin/env bash
# Compatibility entry point: T1101 configuration is applied after Omarchy is installed.
set -euo pipefail
HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec "$HERE/configure-rootfs.sh" "$@"
