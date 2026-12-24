#!/bin/sh
# Automatically switch USB between gadget/debug and OTG host.
# Watches the MediaTek extcon cable state; no polling of the block devices.
set -u
EXT=/sys/devices/platform/extcon_usb/extcon/extcon0/state
ROLE=/sys/class/usb_role/mt_usb-role-switch/role
TOGGLE=/opt/omarchy-tablet/otg-mode.sh
MARK=/run/omarchy-tablet/otg-manual

[ -x "$TOGGLE" ] || exit 1

last_host=
while :; do
	[ -r "$EXT" ] || { sleep 2; continue; }
	host=0
	grep -qx 'USB-HOST=1' "$EXT" && host=1
	# A manual Super+O / otg-mode.sh host|device pauses automatic control,
	# but a cable-state change (keyboard/host adapter plugged or unplugged)
	# clears the override so auto-switching resumes.
	if [ -n "$last_host" ] && [ "$host" != "$last_host" ]; then
		rm -f "$MARK"
	fi
	last_host=$host
	[ -e "$MARK" ] && { sleep 1; continue; }
	role=$(cat "$ROLE" 2>/dev/null || echo '?')
	ctl=$(cat /sys/devices/platform/odm/odm:tran_battery/OTG_CTL 2>/dev/null || echo '?')
	udc=$(cat /sys/kernel/config/usb_gadget/omarchy/UDC 2>/dev/null || echo '')
	if [ "$host" = 1 ] && { [ "$role" != host ] || [ "$ctl" != 1 ] || [ -n "$udc" ]; }; then
		# The kernel may flip the role on plug by itself but leave OTG power
		# off and the gadget bound; force the full host-mode sequence.
		"$TOGGLE" host auto
	elif [ "$host" = 0 ] && { [ "$role" != device ] || [ "$ctl" != 0 ] || [ -z "$udc" ]; }; then
		# The kernel may flip the role on unplug by itself but leave OTG power
		# on and the gadget unbound; force the full device-mode sequence.
		"$TOGGLE" device auto
	fi
	sleep 1
done
