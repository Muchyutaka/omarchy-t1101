#!/bin/sh
# Automatically switch USB between gadget/debug and OTG host.
# Watches the MediaTek extcon cable state; no polling of the block devices.
set -u
EXT=/sys/devices/platform/extcon_usb/extcon/extcon0/state
ROLE=/sys/class/usb_role/mt_usb-role-switch/role
TOGGLE=/opt/omarchy-tablet/otg-mode.sh

[ -x "$TOGGLE" ] || exit 1

while :; do
	[ -r "$EXT" ] || { sleep 2; continue; }
	host=0
	grep -qx 'USB-HOST=1' "$EXT" && host=1
	role=$(cat "$ROLE" 2>/dev/null || echo '?')
	if [ "$host" = 1 ] && [ "$role" != host ]; then
		"$TOGGLE" host
	elif [ "$host" = 0 ] && [ "$role" != device ]; then
		"$TOGGLE" device
	fi
	sleep 1
done
