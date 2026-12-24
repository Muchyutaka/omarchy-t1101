#!/bin/sh
# Reapply T1101 fixes that pacman/Omarchy updates can overwrite.
# Called at boot by t1101-apply-fixes.service and after package transactions
# by /etc/pacman.d/hooks/99-t1101-fixes.hook. Safe to run repeatedly.
set -u

UPOWER_SHA=17d682ec8da39df119989a0ecc66dc4259097dc8930c9779431f29883eb11dae
PATCHED=/opt/omarchy-tablet/upowerd-patched
UPOWERD=/usr/lib/upowerd
LOG=/var/log/t1101-fixes.log

log() { echo "$(date -Is 2>/dev/null) $*" >>"$LOG" 2>/dev/null || :; }
sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }

# Patched upowerd: charger termination, design capacity and nominal voltage.
if [ -f "$PATCHED" ] && [ "$(sha "$PATCHED")" = "$UPOWER_SHA" ]; then
  if [ ! -f "$UPOWERD" ] || [ "$(sha "$UPOWERD")" != "$UPOWER_SHA" ]; then
    install -m 0755 "$PATCHED" "$UPOWERD" && log "reinstalled patched upowerd"
    [ -d /run/systemd/system ] && systemctl try-restart upower.service >/dev/null 2>&1 || :
  fi
else
  log "WARNING: $PATCHED missing or checksum mismatch"
fi

# BlueZ upgrades replace /etc/bluetooth/main.conf; keep the T1101 fast-scan
# tuning (full-duty LE discovery/connect, shorter BR/EDR page timeout).
BTCONF=/etc/bluetooth/main.conf
BTCONF_SRC=/opt/omarchy-tablet/bluetooth-main.conf
if [ -f "$BTCONF_SRC" ]; then
  if [ ! -f "$BTCONF" ] || ! grep -q '^ScanWindowConnect = 0x0060' "$BTCONF"; then
    install -m 0644 "$BTCONF_SRC" "$BTCONF" && log "reapplied Bluetooth fast-scan config"
  fi
fi

# Ask the Bluetooth helper for the direction rather than comparing against
# Quickshell's adapter.enabled, which can lag behind an rfkill change.
BTPANEL=/usr/share/omarchy/shell/plugins/panels/bluetooth/Panel.qml
if [ -f "$BTPANEL" ] && grep -q 'adapter.enabled ? "off" : "on"' "$BTPANEL"; then
  sed -i 's/\["omarchy-bluetooth", adapter.enabled ? "off" : "on"\]/["omarchy-bluetooth", "toggle"]/' "$BTPANEL" &&
    log "reapplied Bluetooth toggle direction fix"
fi

# Skip the 0 Wh battery_tran_auto_test supply in the shell's battery status.
BAT=/usr/bin/omarchy-battery-status
if [ -f "$BAT" ] && ! grep -q battery_tran_auto_test "$BAT"; then
  sed -i '/^while read -r candidate; do$/a\  [[ $candidate == *"/battery_tran_auto_test" ]] && continue' "$BAT" &&
    log "reapplied battery_tran_auto_test skip"
fi

# MediaTek mtk_leds exposes the panel backlight as an LED-class device.
HW=/usr/bin/omarchy-hw-display
if [ -f "$HW" ] && ! grep -q 'leds_path=/sys/class/leds' "$HW"; then
  python3 - "$HW" <<'PYEOF' && log "reapplied LED backlight fallback"
import sys
p = sys.argv[1]
s = open(p).read()
anchor = 'if [[ -n $device ]]; then\n  printf \'%s\\n\' "$device"\nelse\n  exit 1\nfi\n'
insert = """# MediaTek mtk_leds registers the panel backlight under /sys/class/leds
# instead of /sys/class/backlight; brightnessctl drives LED-class devices too.
if [[ -z $device ]]; then
  leds_path=/sys/class/leds
  for candidate in "$leds_path"/lcd-backlight "$leds_path"/*backlight*; do
    if [[ -e $candidate/max_brightness && -e $candidate/brightness ]] && usable "${candidate##*/}"; then
      device="${candidate##*/}"
      break
    fi
  done
fi

"""
if anchor in s and 'leds_path=/sys/class/leds' not in s:
    open(p, 'w').write(s.replace(anchor, insert + anchor))
PYEOF
fi

# MediaTek gen4m exposes unmanaged ap0/wlan1/p2p0 interfaces before wlan0.
# Omarchy's network panel picks the first Wi-Fi device, so skip unmanaged ones.
NETPANEL=/usr/share/omarchy/shell/plugins/panels/network/Panel.qml
if [ -f "$NETPANEL" ] && ! grep -q 'device.nmManaged === false' "$NETPANEL"; then
  if grep -q 'if (!device || device.type !== type) continue' "$NETPANEL"; then
    sed -i '/if (!device || device.type !== type) continue/a\      if (device.nmManaged === false) continue' "$NETPANEL" &&
      log "reapplied network panel unmanaged-device filter"
  fi
fi

# omarchy-refresh-pacman replaces /etc/pacman.conf; keep the T1101 ignores.
PAC=/etc/pacman.conf
if [ -f "$PAC" ] && grep -q '^\[options\]' "$PAC"; then
  if grep -q '^IgnorePkg =' "$PAC"; then
    for pkg in linux-aarch64 upower; do
      if ! grep -qE "^IgnorePkg =.*(^| )${pkg}( |$)" "$PAC"; then
        sed -i "/^IgnorePkg =/s/\$/ $pkg/" "$PAC" && log "added $pkg to IgnorePkg"
      fi
    done
  else
    sed -i '/^\[options\]/a IgnorePkg = linux-aarch64 upower' "$PAC" && log "restored IgnorePkg"
  fi
fi
