#!/bin/sh
# T1101 USB mode switch.
#
#   otg-mode.sh device   - USB gadget (172.16.42.1 debug/SSH link), Type-C sink
#   otg-mode.sh host     - USB host / OTG (keyboard, flash drive), Type-C source
#   otg-mode.sh toggle   - pick the other mode
#   otg-mode.sh clear    - clear the manual override and resume automatic switching
#   otg-mode.sh status   - print current roles
#
# A manual host/device/toggle sets the override marker below, so otg-auto.sh
# does not undo the choice when a cable is plugged or unplugged. Run `clear`
# (or reboot, since /run is wiped) to hand control back to otg-auto.sh.
#
# Wi-Fi works on this port, so use it for SSH when in host mode:
#   TABLET_ADDRESS=192.168.1.130 tools/tablet '...'
set -u

G=/sys/kernel/config/usb_gadget/omarchy
P=/sys/class/typec/port0
OTGCTL=/sys/devices/platform/odm/odm:tran_battery/OTG_CTL
MARK=/run/omarchy-tablet/otg-manual

mark_manual() { mkdir -p "${MARK%/*}" 2>/dev/null && : > "$MARK" 2>/dev/null || true; }

cur_role() { cat "$P/preferred_role" 2>/dev/null || echo '?'; }
cur_udc()  { cat "$G/UDC" 2>/dev/null || echo ''; }
data_role() { cat "$P/data_role" 2>/dev/null || echo '?'; }

# When OTG host mode is active a physical keyboard/mouse may be attached, so
# suppress squeekboard auto-show (and hide it immediately). Restore on device.
osk_enable() {
  runuser -u hypr -- env XDG_RUNTIME_DIR=/run/user/1001 \
    DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus HOME=/home/hypr \
    sh -c 'gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled "$1";
           if [ "$1" = false ]; then
             gdbus call --session --dest sm.puri.OSK0 --object-path /sm/puri/OSK0 \
               --method sm.puri.OSK0.SetVisible false >/dev/null 2>&1 || true
           fi' _ "$1" >/dev/null 2>&1 || true
}

case "${1:-status}" in
status)
	echo "preferred_role=$(cur_role) data_role=$(data_role) UDC=$(cur_udc) otg_ctl=$(cat "$OTGCTL" 2>/dev/null || echo '?') manual_override=$([ -e "$MARK" ] && echo yes || echo no)"
	if [ -f /sys/class/typec/port0-partner/accessory_mode ]; then
		echo "partner_accessory=$(cat /sys/class/typec/port0-partner/accessory_mode)"
	fi
	;;
device)
	# Stop host mode first: drop VBUS/source and go back to sink.
	echo sink > "$P/preferred_role" 2>/dev/null || true
	echo device > /sys/class/usb_role/mt_usb-role-switch/role 2>/dev/null || true
	[ -w "$OTGCTL" ] && echo 0 > "$OTGCTL" 2>/dev/null || true
	# cmode=1 is the normal/OTG-capable mode (cmode=0 forces device-only).
	for f in /sys/class/udc/*/device/cmode /sys/devices/platform/soc/mt_usb/cmode; do
		[ -w "$f" ] && echo 1 > "$f" 2>/dev/null || true
	done
	# Re-attach the gadget if the debug service did not do it already.
	if [ -z "$(cur_udc)" ] || [ "$(cur_udc)" != musb-hdrc ]; then
		[ -n "$(cur_udc)" ] && echo "" > "$G/UDC" 2>/dev/null
		# The MediaTek musb controller is the real device controller; dummy_udc
		# is only a test gadget and gives no physical USB link.
		if [ -e /sys/class/udc/musb-hdrc ]; then
			echo musb-hdrc > "$G/UDC" 2>/dev/null
		else
			for u in /sys/class/udc/*; do
				[ -e "$u" ] || continue
				echo "$(basename "$u")" > "$G/UDC" 2>/dev/null && break
			done
		fi
	fi
	systemctl restart omarchy-usb-gadget.service 2>/dev/null || true
	osk_enable true
	[ "${2:-}" = auto ] || mark_manual
	echo "device: preferred_role=$(cur_role) UDC=$(cur_udc)"
	;;
host)
	osk_enable false
	# The gadget watcher must not re-bind while we are in host mode.
	systemctl stop omarchy-usb-gadget.service 2>/dev/null || true
	[ -n "$(cur_udc)" ] && echo "" > "$G/UDC" 2>/dev/null
	# The usb_role switch is the real MUSB role control. preferred_role only
	# tells the Type-C/PD manager what we want.
	echo source > "$P/preferred_role" 2>/dev/null || true
	# cmode=1 lets MUSB become host; cmode=0 forces device-only.
	for f in /sys/class/udc/*/device/cmode /sys/devices/platform/soc/mt_usb/cmode; do
		[ -w "$f" ] && echo 1 > "$f" 2>/dev/null || true
	done
	if echo host > /sys/class/usb_role/mt_usb-role-switch/role 2>/dev/null &&
	   { [ ! -w "$OTGCTL" ] || echo 1 > "$OTGCTL" 2>/dev/null; }; then
		[ "${2:-}" = auto ] || mark_manual
		echo "host: role=$(cat /sys/class/usb_role/mt_usb-role-switch/role) preferred_role=$(cur_role) data_role=$(data_role)"
		echo "Plug/re-plug the USB device after switching; enumeration follows ID_GROUND." >&2
	else
		echo "host: could not set the usb_role switch to host" >&2
		exit 1
	fi
	;;
toggle)
	if [ "$(cat /sys/class/usb_role/mt_usb-role-switch/role 2>/dev/null)" = host ]; then
		exec "$0" device
	else
		exec "$0" host
	fi
	;;
clear)
	rm -f "$MARK"
	echo "manual override cleared; otg-auto will switch on the next check"
	;;
*)
	echo "usage: $0 device|host|toggle|clear|status" >&2
	exit 2
	;;
esac
