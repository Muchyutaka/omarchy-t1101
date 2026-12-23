#!/bin/bash
# Build patched upowerd 1.91.5 on the T1101 tablet and install /usr/lib/upowerd.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=/opt/omarchy-tablet/build/upower
TARBALL="$HERE/upower-v1.91.5.tar.bz2"
PATCH="$HERE/upower-t1101.patch"

[[ -f $TARBALL ]] || { echo "missing $TARBALL" >&2; exit 1; }
[[ -f $PATCH ]] || { echo "missing $PATCH" >&2; exit 1; }

mkdir -p "$WORK"
cd "$WORK"
rm -rf upower-v1.91.5 build
tar -xjf "$TARBALL"
cd upower-v1.91.5
patch -p1 < "$PATCH"
meson setup ../build . \
  --prefix=/usr \
  -Dman=false -Dgtk-doc=false -Dintrospection=disabled -Dinstalled_tests=false
meson compile -C ../build src/upowerd
install -m 0755 ../build/src/upowerd /usr/lib/upowerd
systemctl restart upower.service
echo "Installed patched /usr/lib/upowerd"
