#!/bin/sh
# hw-up.sh: bring up the tablet's vendor hardware at boot (run by omarchy-hw.service).
# Order matters: Wi-Fi driver modules are loaded only by wifi-up.sh AFTER mtk-wmt-init's loader stage
# (wlan_drv_gen4m_6789 latches the EMI base at insmod). In power-off-charging mode
# (androidboot.mode=charger) only power/gauge hardware comes up.
D=/opt/omarchy-tablet
cd "$D" || exit 1
mkdir -p /run/omarchy-hw /run/mtk-wmt
# Keep the tablet receiving power when connected; OTG can be requested manually.
[ -w /sys/class/typec/port0/preferred_role ] && echo sink > /sys/class/typec/port0/preferred_role
BL=/sys/class/leds/lcd-backlight
setbl() { [ -w "$BL/brightness" ] && echo $(( $(cat "$BL/max_brightness") * $1 / 100 )) > "$BL/brightness"; }
./mount-vendor.sh || { echo "hw-up: mount-vendor failed" > /dev/kmsg; exit 1; }
# Stock GKI has FW_LOADER_USER_HELPER=y without fallback; WMT_SOC.cfg and ROM-patch firmware are
# looked up through request_firmware() relative to this path, so set it before insmod'ing connsys.
FW=/sys/module/firmware_class/parameters/path
if [ -w "$FW" ]; then
	echo /vendor/firmware > "$FW"
	echo "hw-up: firmware_class.path=$(cat "$FW")" > /dev/kmsg
else
	echo "hw-up: WARNING firmware_class.path missing" > /dev/kmsg
fi
# On the T1101 the kernel loader ignores firmware_class.path for direct loads
# (touch and speaker-amp firmware failed with -ENOENT from /vendor/firmware but
# loaded from /lib/firmware). Expose Main's vendor firmware read-only through
# the standard /lib/firmware/updates directory; nothing proprietary is stored
# in the image.
mkdir -p /lib/firmware/updates
if ! grep -q " /lib/firmware/updates " /proc/mounts; then
	mount --bind /vendor/firmware /lib/firmware/updates && mount -o remount,bind,ro /lib/firmware/updates
fi
echo "hw-up: vendor firmware at /lib/firmware/updates: $(ls /lib/firmware/updates 2>/dev/null | wc -l) files" > /dev/kmsg
if grep -q 'androidboot.mode = "charger"' /proc/bootconfig 2>/dev/null; then
	: > /run/omarchy-hw/charger-mode
	echo "hw-up: charger mode: power/gauge only" > /dev/kmsg
	./load-modules.sh load-power.list load-extra.list
	setbl 5
	exit 0
fi
setbl 40
./load-modules.sh load-zram.list
./load-modules.sh load-power.list load-gpu.list load-audio.list load-extra.list load-conn-nowifi.list
./load-modules.sh load-touch.list
./load-modules.sh load-sensors.list
# Wi-Fi/Bluetooth bring-up. On the first T1101 boot, wifi-up failed because
# WMT firmware could not be read (see the /lib/firmware/updates bind above) and
# bt-up then re-ran the WMT loader, which panicked the kernel in wmt_drv's
# devapc callback registration (__list_add_valid BUG). Opt out with
#   touch /etc/omarchy-tablet/disable-connsys
CONNSYS=1
[ -e /etc/omarchy-tablet/disable-connsys ] && CONNSYS=0
# The WMT SOC_HW_INIT ioctl must run at most once per boot: a second call
# re-registers wmt_drv's devapc callback and panics the kernel. bt-up.sh starts
# mtk-wmt-init itself when the launcher is not ready, so it only runs after a
# successful wifi-up.
WIFI_OK=0
if [ "$CONNSYS" != 1 ]; then
	echo "hw-up: Wi-Fi/Bluetooth bring-up disabled by /etc/omarchy-tablet/disable-connsys" > /dev/kmsg
elif [ -x "$D/mtk-wmt-init" ] && [ -f "$D/wifi-up.sh" ]; then
	if BIN=$D/mtk-wmt-init MODDIR=/vendor_dlkm/lib/modules sh ./wifi-up.sh > /run/mtk-wmt/wifi-up.out 2>&1; then
		WIFI_OK=1
	else
		echo "hw-up: wifi-up failed ($?); Bluetooth skipped to avoid a second WMT init" > /dev/kmsg
	fi
else
	echo "hw-up: wifi helpers missing, skipping" > /dev/kmsg
fi
if [ -w /proc/net/wlan/dbgLevel ]; then
	i=0
	while [ "$i" -lt 32 ]; do
		printf '0x%02x:0x03\n' "$i" > /proc/net/wlan/dbgLevel
		i=$((i + 1))
	done
fi
if [ "$CONNSYS" != 1 ] || [ "$WIFI_OK" != 1 ]; then
	:
elif [ -x "$D/mtk-bt-bridge" ] && [ -x "$D/mtk-wmt-init" ] && [ -f "$D/bt-up.sh" ]; then
	BR=$D/mtk-bt-bridge INIT=$D/mtk-wmt-init sh ./bt-up.sh > /run/omarchy-hw/bt-up.out 2>&1 || echo "hw-up: bt-up failed ($?)" > /dev/kmsg
else
	echo "hw-up: bluetooth helpers missing, skipping" > /dev/kmsg
fi
echo "hw-up: done: $(grep -c '^ok' /run/omarchy-hw/load.log) modules, wlan0=$([ -e /sys/class/net/wlan0 ] && echo yes || echo no), hci0=$([ -e /sys/class/bluetooth/hci0 ] && echo yes || echo no)" > /dev/kmsg
