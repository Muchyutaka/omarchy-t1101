#!/usr/bin/env bash
# Configure the installed ALARM + Omarchy tree for the T1101 Android/GKI boot chain.
set -euo pipefail

ROOT=${1:?usage: configure-rootfs.sh <root-tree> <repository>}
REPO=${2:?usage: configure-rootfs.sh <root-tree> <repository>}
[[ $EUID -eq 0 ]] || { echo "configure-rootfs.sh must run as root" >&2; exit 1; }
[[ -d $ROOT/usr/share/omarchy && -x $ROOT/usr/bin/pacman ]] || {
  echo "Target tree is not a configured Arch Linux ARM + Omarchy root: $ROOT" >&2
  exit 1
}

chroot_target() { chroot "$ROOT" "$@"; }

# The factory alarm account has a public default password in the ALARM tarball.
# Keep it locked and unavailable; root and hypr get explicit defaults below.
chroot_target /usr/bin/passwd --lock alarm >/dev/null
chroot_target /usr/bin/usermod --shell /usr/bin/nologin alarm
chroot_target /usr/bin/groupadd --force audio
chroot_target /usr/bin/groupadd --force video
chroot_target /usr/bin/groupadd --force input
chroot_target /usr/bin/groupadd --force render
chroot_target /usr/bin/groupadd --force seat
chroot_target /usr/bin/groupadd --force wheel
chroot_target /usr/bin/groupadd --force rfkill
chroot_target /usr/bin/useradd --create-home --uid 1001 --user-group \
  --groups wheel,video,render,input,audio,seat,rfkill --shell /usr/bin/bash hypr
# Default passwords for fresh images: root for SSH and hypr for desktop/sudo.
# Change both after first login.
printf 'root:admin\nhypr:admin\n' | chroot_target /usr/bin/chpasswd
# useradd copies /etc/skel; assert the brand-new home belongs to hypr before it
# is used as HOME below.
chown -R 1001:1001 "$ROOT/home/hypr"
install -d -o 1001 -g 1001 -m 0755 "$ROOT/home/hypr/Pictures/Screenshots"

# Password SSH for root; no builder key is needed. The overlay config enables
# root password login, and root gets default password admin above.
install -d -m 0755 "$ROOT/etc/ssh/sshd_config.d"
install -m 0644 "$REPO/rootfs/overlay/etc/ssh/sshd_config.d/10-omarchy-tablet.conf" \
  "$ROOT/etc/ssh/sshd_config.d/10-omarchy-tablet.conf"

# sudo ships with %wheel commented out; enable password sudo for the desktop account.
install -d -m 0750 "$ROOT/etc/sudoers.d"
install -m 0440 "$REPO/rootfs/overlay/etc/sudoers.d/10-wheel" \
  "$ROOT/etc/sudoers.d/10-wheel"
chown 0:0 "$ROOT/etc/sudoers.d/10-wheel"
install -m 0440 "$REPO/rootfs/overlay/etc/sudoers.d/20-t1101-otg" \
  "$ROOT/etc/sudoers.d/20-t1101-otg"
chown 0:0 "$ROOT/etc/sudoers.d/20-t1101-otg"

printf '%s\n' omarchy-tablet >"$ROOT/etc/hostname"
cat >"$ROOT/etc/hosts" <<'EOF'
127.0.0.1 localhost
::1       localhost
127.0.1.1 omarchy-tablet
EOF
if ! grep -q '^en_US.UTF-8 UTF-8$' "$ROOT/etc/locale.gen"; then
  printf '%s\n' 'en_US.UTF-8 UTF-8' >>"$ROOT/etc/locale.gen"
fi
printf '%s\n' 'LANG=en_US.UTF-8' >"$ROOT/etc/locale.conf"
chroot_target /usr/bin/locale-gen
# Detect the initial timezone from the network on connection up. YouTube's
# BotGuard PO token stays unattested when the browser runs in UTC (SABR
# playback fails around 0:45), so a non-UTC local timezone is required.
install -d -m 0755 "$ROOT/etc/NetworkManager/dispatcher.d"
install -D -m 0755 "$REPO/rootfs/onboard/scrcpy" "$ROOT/usr/local/bin/scrcpy"
install -m 0755 "$REPO/rootfs/onboard/91-omarchy-timezone" \
  "$ROOT/etc/NetworkManager/dispatcher.d/91-omarchy-timezone"
install -d -m 0755 "$ROOT/var/lib/omarchy-tablet"

# Arch Linux ARM's resolv.conf points at resolved's non-stub file. Omarchy uses
# systemd-resolved's loopback stub, while NetworkManager owns wlan0.
rm -f "$ROOT/etc/resolv.conf"
ln -s ../run/systemd/resolve/stub-resolv.conf "$ROOT/etc/resolv.conf"
install -d -m 0755 "$ROOT/etc/NetworkManager/conf.d"
cat >"$ROOT/etc/NetworkManager/conf.d/20-omarchy-tablet-usb.conf" <<'EOF'
[main]
dns=systemd-resolved

# The configfs gadget keeps the initramfs USB debug link across switch_root.
# Leave that fixed-address link and vendor virtual interfaces outside NM.
[keyfile]
unmanaged-devices=mac:02:a1:b2:c3:d4:01;mac:02:a1:b2:c3:d4:11;interface-name:wlan1;interface-name:p2p0;interface-name:ap0;interface-name:dummy0;interface-name:ifb0;interface-name:ifb1
EOF

install -d -m 0755 "$ROOT/etc/systemd/journald.conf.d" \
  "$ROOT/etc/systemd/system" "$ROOT/etc/systemd/system/sshd.service.d" \
  "$ROOT/etc/systemd/system/greetd.service.d" \
  "$ROOT/etc/systemd/system/systemd-zram-setup@.service.d" \
  "$ROOT/etc/sysctl.d" "$ROOT/usr/local/sbin" "$ROOT/opt/omarchy-tablet"
install -m 0755 "$REPO/rootfs/overlay/usr/local/sbin/omarchy-tablet-grow-root" \
  "$ROOT/usr/local/sbin/omarchy-tablet-grow-root"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/journald.conf.d/10-persistent.conf" \
  "$ROOT/etc/systemd/journald.conf.d/10-persistent.conf"
install -m 0644 "$REPO/rootfs/overlay/etc/bluetooth/main.conf" \
  "$ROOT/opt/omarchy-tablet/bluetooth-main.conf"
install -D -m 0644 "$REPO/rootfs/overlay/etc/bluetooth/main.conf" \
  "$ROOT/etc/bluetooth/main.conf"
install -m 0644 "$REPO/rootfs/onboard/90-omarchy-quiet.conf" "$ROOT/etc/sysctl.d/90-omarchy-quiet.conf"

# Move the vendor bring-up scripts and generated connectivity helpers into the
# target. No vendor firmware or proprietary .ko files are copied into the image.
for f in "$REPO"/rootfs/onboard/*.sh; do
  install -m 0755 "$f" "$ROOT/opt/omarchy-tablet/${f##*/}"
done
install -m 0755 "$REPO/rootfs/onboard/power-vol-screenshot.py" \
  "$ROOT/opt/omarchy-tablet/power-vol-screenshot.py"
for f in "$REPO"/rootfs/onboard/*.list; do
  install -m 0644 "$f" "$ROOT/opt/omarchy-tablet/${f##*/}"
done
for f in "$REPO"/connectivity/scripts/*.sh "$REPO"/rootfs/onboard/otg-mode.sh "$REPO"/rootfs/onboard/otg-auto.sh \
  "$REPO"/rootfs/onboard/start-osk.sh; do
  install -m 0755 "$f" "$ROOT/opt/omarchy-tablet/${f##*/}"
done
install -m 0644 "$REPO/rootfs/onboard/otg-auto.service" \
  "$ROOT/etc/systemd/system/otg-auto.service"
install -m 0755 "$REPO/connectivity/out/mtk-wmt-init" "$ROOT/opt/omarchy-tablet/mtk-wmt-init"
install -m 0755 "$REPO/connectivity/out/mtk-bt-bridge" "$ROOT/opt/omarchy-tablet/mtk-bt-bridge"
# Fuel-gauge netlink handshake (replaces Android's fuelgauged so the in-kernel
# GM3.0 algorithm reports capacity). Built in rootfs.yml as static aarch64.
[[ -x $REPO/power/out/fgd-kernel-mode ]] || {
  echo "Build power/out/fgd-kernel-mode first" >&2
  exit 1
}
install -m 0755 "$REPO/power/out/fgd-kernel-mode" "$ROOT/opt/omarchy-tablet/fgd-kernel-mode"
install -m 0644 "$REPO/power/systemd/fgd-kernel-mode.service" \
  "$ROOT/etc/systemd/system/fgd-kernel-mode.service"
install -m 0755 "$REPO/rootfs/onboard/battery-ui-sync.py" \
  "$ROOT/opt/omarchy-tablet/battery-ui-sync.py"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/t1101-battery-ui-sync.service" \
  "$ROOT/etc/systemd/system/t1101-battery-ui-sync.service"
install -m 0644 "$REPO/rootfs/onboard/omarchy-hw.service" \
  "$ROOT/etc/systemd/system/omarchy-hw.service"

sed '1s|.*|#!/bin/sh|' "$REPO/initramfs/initramfs-src/bin/usb-gadget" >"$ROOT/usr/local/sbin/omarchy-usb-gadget"
chmod 0755 "$ROOT/usr/local/sbin/omarchy-usb-gadget"
chown 0:0 "$ROOT/usr/local/sbin/omarchy-usb-gadget"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/omarchy-usb-gadget.service" \
  "$ROOT/etc/systemd/system/omarchy-usb-gadget.service"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/omarchy-tablet-grow-root.service" \
  "$ROOT/etc/systemd/system/omarchy-tablet-grow-root.service"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/omarchy-tablet-screenshot-key.service" \
  "$ROOT/etc/systemd/system/omarchy-tablet-screenshot-key.service"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/omarchy-tablet-ssh-hostkeys.service" \
  "$ROOT/etc/systemd/system/omarchy-tablet-ssh-hostkeys.service"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/tablet-touch-boost.service" \
  "$ROOT/etc/systemd/system/tablet-touch-boost.service"
install -d -m 0755 "$ROOT/opt/omarchy-tablet/perf"
install -m 0755 "$REPO/rootfs/onboard/tablet-touch-boost" \
  "$ROOT/opt/omarchy-tablet/perf/tablet-touch-boost"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/sshd.service.d/10-tablet-hostkeys.conf" \
  "$ROOT/etc/systemd/system/sshd.service.d/10-tablet-hostkeys.conf"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/greetd.service.d/10-tablet-charger.conf" \
  "$ROOT/etc/systemd/system/greetd.service.d/10-tablet-charger.conf"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/systemd-zram-setup@.service.d/10-tablet-charger.conf" \
  "$ROOT/etc/systemd/system/systemd-zram-setup@.service.d/10-tablet-charger.conf"
install -m 0644 "$ROOT/usr/share/omarchy/install/provisioning/omarchy-provision-hardware.service" \
  "$ROOT/etc/systemd/system/omarchy-provision-hardware.service"

install -d -m 0755 "$ROOT/etc/systemd/system/multi-user.target.wants"
# Enable services in the offline target, without trying to start services on the
# builder. The network gadget remains usable if Wi-Fi initialization fails.
for unit in NetworkManager.service systemd-resolved.service systemd-timesyncd.service sshd.service \
  bluetooth.service greetd.service cups.socket cups.path avahi-daemon.service docker.socket \
  systemd-oomd.service power-profiles-daemon.service omarchy-usb-gadget.service omarchy-hw.service \
  omarchy-tablet-grow-root.service omarchy-tablet-ssh-hostkeys.service \
  omarchy-tablet-screenshot-key.service tablet-touch-boost.service \
  omarchy-provision-hardware.service otg-auto.service fgd-kernel-mode.service \
  t1101-battery-ui-sync.service; do
  systemctl --root="$ROOT" enable "$unit"
done
# fcitx5 claims Hyprland's single input-method slot, which stops squeekboard
# from receiving text-focus events. Mask both the system and user unit so the
# on-screen keyboard auto-shows in text fields.
systemctl --root="$ROOT" disable omarchy-fcitx5.service 2>/dev/null || true
systemctl --root="$ROOT" mask omarchy-fcitx5.service 2>/dev/null || true
install -d -m 0755 "$ROOT/etc/systemd/user"
ln -sfn /dev/null "$ROOT/etc/systemd/user/omarchy-fcitx5.service"
for unit in iwd.service systemd-networkd.service systemd-networkd.socket \
  systemd-networkd-varlink.socket systemd-networkd-varlink-metrics.socket \
  systemd-networkd-resolve-hook.socket systemd-networkd-wait-online.service; do
  systemctl --root="$ROOT" disable "$unit" 2>/dev/null || true
done
systemctl --root="$ROOT" mask NetworkManager-wait-online.service
systemctl --root="$ROOT" mask systemd-networkd-wait-online.service

# Set Omarchy's login screen to autologin to the tablet owner; this runs the
# packaged helper so its greetd/PAM configuration follows Omarchy.
chroot_target /usr/bin/omarchy-system-login hypr --autologin
# The controlled setup skips Omarchy's lock-screen step; without its PAM file
# the shell refuses to lock ("missing-pam") and warns on every suspend.
chroot_target /usr/bin/env OMARCHY_PATH=/usr/share/omarchy OMARCHY_INSTALL_USER=hypr \
  /usr/bin/omarchy-apply-lock
[[ -f $ROOT/etc/pam.d/omarchy-lock-password ]] || {
  echo "omarchy-apply-lock did not create /etc/pam.d/omarchy-lock-password" >&2
  exit 1
}

# Complete Omarchy's normal first-install user provisioning against /etc/skel.
# Its iso-chroot context seeds configs but avoids desktop-only retint/IPC work.
# The user finalizer includes a VM tuning leaf; mask only that detector while it
# runs so the GitHub runner's virtualization is never baked into the tablet.
HWVM_STUB_DIR=$(mktemp -d "${TMPDIR:-/tmp}/t1101-hwvm-stub.XXXXXX")
HWVM_STUB=$HWVM_STUB_DIR/omarchy-hw-vm
printf '#!/bin/sh\nexit 1\n' >"$HWVM_STUB"
chmod 0755 "$HWVM_STUB"
restore_hwvm_detector() {
  umount "$ROOT/usr/bin/omarchy-hw-vm" 2>/dev/null || true
  rm -rf "$HWVM_STUB_DIR"
}
trap restore_hwvm_detector EXIT
mount --bind "$HWVM_STUB" "$ROOT/usr/bin/omarchy-hw-vm"
# Run in a clean, explicit environment: the build host's XDG/TMP variables
# must never reach the target user's provisioning scripts. Drop root with
# chroot --userspec so no su/runuser PAM session (or environment) is involved.
if ! chroot --userspec=1001:1001 "$ROOT" /usr/bin/env -i \
  HOME=/home/hypr USER=hypr LOGNAME=hypr SHELL=/usr/bin/bash \
  LANG=en_US.UTF-8 \
  XDG_CONFIG_HOME=/home/hypr/.config \
  XDG_DATA_HOME=/home/hypr/.local/share \
  XDG_STATE_HOME=/home/hypr/.local/state \
  XDG_CACHE_HOME=/home/hypr/.cache \
  PATH=/usr/share/omarchy/bin:/usr/local/sbin:/usr/local/bin:/usr/bin \
  OMARCHY_PATH=/usr/share/omarchy OMARCHY_INSTALL=/usr/share/omarchy/install \
  OMARCHY_SETUP_CONTEXT=iso-chroot MISE_OFFLINE=1 \
  /usr/bin/omarchy-provision-user --force --first-install; then
  echo "omarchy-provision-user failed; target home state:" >&2
  stat -c '%U:%G %a %n' "$ROOT/home/hypr" "$ROOT/home/hypr/.config" \
    "$ROOT/home/hypr/.config/user-dirs.dirs" 2>&1 >&2 || true
  exit 1
fi
restore_hwvm_detector
trap - EXIT

# This first boot is headless with respect to user authentication: no account
# idle lock/saver stay off by default until the owner opts in (the desktop
# password is "admin" by default, so change it before enabling lock). Do not
# edit the package-owned Omarchy defaults.
chroot_target /usr/bin/python3 - <<'PY'
import json
from pathlib import Path
p = Path('/home/hypr/.config/omarchy/shell.json')
data = json.loads(p.read_text())
data['idle'] = {'screensaver': 0, 'lock': 0}
p.write_text(json.dumps(data, indent=2) + '\n')
PY
# Panel: 90Hz (60Hz backup on the live tablet), scale 1.5, rotation from
# tablet-transform; GDK_SCALE=1 so GTK/XWayland matches. Matches live tablet.
# Host-side install/chown must use numeric hypr IDs (1001); the builder
# host does not have the target's hypr user in /etc/passwd.
install -D -m 0644 -o 1001 -g 1001 "$REPO/omarchy/staged/monitors.lua" \
  "$ROOT/home/hypr/.config/hypr/monitors.lua"
# The vendor DSI driver garbles live 60/90 Hz switches unless DPMS is cycled;
# shadow Omarchy's resolution helper for the built-in panel only.
install -m 0755 "$REPO/rootfs/onboard/t1101-monitor-resolution" \
  "$ROOT/usr/local/bin/omarchy-hyprland-monitor-resolution"
install -D -m 0644 -o 1001 -g 1001 "$REPO/omarchy/staged/looknfeel.lua" \
  "$ROOT/home/hypr/.config/hypr/looknfeel.lua"
install -D -m 0644 -o 1001 -g 1001 "$REPO/omarchy/staged/t1101.lua" \
  "$ROOT/home/hypr/.config/hypr/t1101.lua"
HYPRLUA="$ROOT/home/hypr/.config/hypr/hyprland.lua"
if [ -f "$HYPRLUA" ] && ! grep -q 'hypr\.t1101' "$HYPRLUA"; then
  printf '\nrequire("hypr.t1101")\n' >>"$HYPRLUA"
fi

# Patched upowerd: corrects the stuck charging icon when the charger terminates
# (battery status stays Charging with current_now=0) and the 10x-small design
# capacity. Built from pinned UPower 1.91.5 + rootfs/upower/upower-t1101.patch.
UPower_SHA=a4571815da6f89c8ea1a3cb8162a1e935f2e32457f00ab9584616b52e5ce8385
[[ $(sha256sum "$REPO/rootfs/prebuilt/upowerd-patched" | awk '{print $1}') == "$UPower_SHA" ]] || {
  echo "Patched upowerd checksum mismatch" >&2
  exit 1
}
install -m 0755 "$REPO/rootfs/prebuilt/upowerd-patched" "$ROOT/usr/lib/upowerd"
# Keep a verified copy so updates can be repaired offline after an upower upgrade.
install -m 0755 "$REPO/rootfs/prebuilt/upowerd-patched" "$ROOT/opt/omarchy-tablet/upowerd-patched"

# Reapply the patched upowerd, omarchy-battery-status skip, LED-class backlight
# fallback and pacman IgnorePkg on boot and after package updates.
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/t1101-apply-fixes.service" \
  "$ROOT/etc/systemd/system/t1101-apply-fixes.service"
install -D -m 0644 "$REPO/rootfs/overlay/etc/pacman.d/hooks/99-t1101-fixes.hook" \
  "$ROOT/etc/pacman.d/hooks/99-t1101-fixes.hook"
systemctl --root="$ROOT" enable t1101-apply-fixes.service >/dev/null
chroot_target /opt/omarchy-tablet/apply-t1101-fixes.sh

# T1101 ALSA UCM + WirePlumber profile (dual-speaker route, S16LE capture).
install -d "$ROOT/usr/share/alsa/ucm2/MediaTek" \
  "$ROOT/usr/share/alsa/ucm2/conf.d/mt6789-mt6366" "$ROOT/etc/alsa/conf.d"
cp -a "$REPO/rootfs/audio/ucm2/MediaTek/mt6789-mt6366" \
  "$ROOT/usr/share/alsa/ucm2/MediaTek/"
ln -sf "../../MediaTek/mt6789-mt6366/mt6789-mt6366.conf" \
  "$ROOT/usr/share/alsa/ucm2/conf.d/mt6789-mt6366/mt6789-mt6366.conf"
install -m 0644 "$REPO/rootfs/audio/tablet-speaker.conf" \
  "$ROOT/etc/alsa/conf.d/99-tablet-speaker.conf"
install -D -o 1001 -g 1001 -m 0644 "$REPO/rootfs/audio/51-tablet-speaker.conf" \
  "$ROOT/home/hypr/.config/wireplumber/wireplumber.conf.d/51-tablet-speaker.conf"

# MediaTek DRM's hardware cursor plane corrupts scanout on the T1101 when a
# USB mouse moves. Use Hyprland's software cursor instead.
F="$ROOT/home/hypr/.config/hypr/looknfeel.lua"
if [ -f "$F" ] && ! grep -q no_hardware_cursors "$F"; then
  cat >>"$F" <<'EOF'

-- T1101 MediaTek DRM: hardware cursor plane corrupts scanout with a USB mouse.
hl.config({ cursor = { no_hardware_cursors = true } })


EOF
fi
# Android has no DMI tables, so fastfetch's host module prints the raw SoC
# codename. Keep Omarchy's entire default layout and only change that one line.
FF="$ROOT/etc/fastfetch/config.jsonc"
if [ -f "$FF" ] && ! grep -q 'TECNO MegaPad 11 (T1101)' "$FF"; then
  python3 - "$FF" <<'PYEOF'
import sys
p = sys.argv[1]
s = open(p).read()
a = (
    '    {\n'
    '      "type": "host",\n'
    '      "key": "\uf109 PC",\n'
    '      "keyColor": "green"\n'
    '    },'
)
b = (
    '    {\n'
    '      "type": "custom",\n'
    '      "key": "\uf109 PC",\n'
    '      "keyColor": "green",\n'
    '      "format": "TECNO MegaPad 11 (T1101)"\n'
    '    },'
)
if s.count(a) == 1:
    open(p, 'w').write(s.replace(a, b))
PYEOF
fi

# Show fastfetch when a local interactive terminal (foot) opens.
B="$ROOT/home/hypr/.bashrc"
if [ -f "$B" ] && ! grep -q t1101-fastfetch "$B"; then
  cat >>"$B" <<'EOF'

# T1101: show system info when a local interactive terminal opens.
if [[ $- == *i* && -t 1 && -z ${SSH_CONNECTION:-} ]] && command -v fastfetch >/dev/null 2>&1; then
  fastfetch
fi
EOF
fi

# Device udev rules required by GPU, auto-rotate and battery reporting.
install -m 0644 "$REPO/rootfs/overlay/etc/udev/rules.d/99-tablet-gpu.rules" \
  "$ROOT/etc/udev/rules.d/99-tablet-gpu.rules"
install -m 0644 "$REPO/rootfs/overlay/etc/udev/rules.d/99-t1101-upower.rules" \
  "$ROOT/etc/udev/rules.d/99-t1101-upower.rules"
install -m 0644 "$REPO/rootfs/overlay/etc/udev/rules.d/99-t1101-rfkill.rules" \
  "$ROOT/etc/udev/rules.d/99-t1101-rfkill.rules"
install -m 0644 "$REPO/sensors/99-tablet-sensors.rules" \
  "$ROOT/etc/udev/rules.d/99-tablet-sensors.rules"

# Chrome GPU flags (Mali via panvk-apps --gpu-launcher).
install -D -m 0644 -o 1001 -g 1001 "$REPO/rootfs/onboard/chrome-gpu-flags.conf" \
  "$ROOT/home/hypr/.config/chrome-flags.conf"
install -D -m 0644 -o 1001 -g 1001 "$REPO/rootfs/onboard/chrome-gpu-flags.conf" \
  "$ROOT/home/hypr/.config/chromium-flags.conf"

# Arch Chromium is the installed browser with stateful V4L2 support; make it
# the default for links and YouTube web apps (Google Chrome is VA-API only).
python3 - "$ROOT/home/hypr/.config/mimeapps.list" <<'PY'
import sys
from pathlib import Path
p = Path(sys.argv[1])
keys = ['text/html', 'x-scheme-handler/http', 'x-scheme-handler/https',
        'x-scheme-handler/about', 'x-scheme-handler/unknown']
lines = p.read_text().splitlines() if p.exists() else []
out, seen, in_default = [], set(), False
for line in lines:
    if line.lstrip().startswith('['):
        if in_default:
            for k in keys:
                if k not in seen:
                    out.append(f'{k}=chromium.desktop'); seen.add(k)
        in_default = line.strip() == '[Default Applications]'
        out.append(line)
        continue
    if in_default and '=' in line:
        k = line.split('=', 1)[0].strip()
        if k in keys:
            if k not in seen:
                out.append(f'{k}=chromium.desktop'); seen.add(k)
            continue
    out.append(line)
if in_default:
    for k in keys:
        if k not in seen:
            out.append(f'{k}=chromium.desktop')
if not any(k.startswith('[') for k in lines):
    out.append('[Default Applications]')
    out.extend(f'{k}=chromium.desktop' for k in keys)
p.parent.mkdir(parents=True, exist_ok=True)
p.write_text('\n'.join(out) + '\n')
PY
chown 1001:1001 "$ROOT/home/hypr/.config/mimeapps.list" 2>/dev/null || true

# Native MediaTek VCU hardware video decode. Sources and service files are
# installed here; ensure-runtime.sh builds the small helpers and stages the
# guarded copy of the stock decoder module on the tablet at first start.
install -d -m 0755 "$ROOT/opt/omarchy-tablet/video"/{runtime,probes,lib,modules,youtube-h264,src}
install -m 0755 "$REPO/rootfs/onboard/video/ensure-runtime.sh" \
  "$ROOT/opt/omarchy-tablet/video/ensure-runtime.sh"
install -m 0755 "$REPO/rootfs/onboard/video/prepare-trial.sh" \
  "$ROOT/opt/omarchy-tablet/video/prepare-trial.sh"
install -m 0755 "$REPO/rootfs/onboard/video/guard-mmap-module.py" \
  "$ROOT/opt/omarchy-tablet/video/guard-mmap-module.py"
install -m 0755 "$REPO"/rootfs/onboard/video/runtime/{browser-access.py,supervisor.py,native-arm-policy.py,runtime-inner.sh} \
  "$ROOT/opt/omarchy-tablet/video/runtime/"
install -m 0644 "$REPO/rootfs/onboard/video/runtime/ld.config.txt" \
  "$ROOT/opt/omarchy-tablet/video/runtime/"
install -m 0644 "$REPO"/rootfs/onboard/video/youtube-h264/* \
  "$ROOT/opt/omarchy-tablet/video/youtube-h264/"
install -m 0644 "$REPO"/rootfs/onboard/video/src/* \
  "$ROOT/opt/omarchy-tablet/video/src/"
install -m 0644 "$REPO/rootfs/overlay/etc/systemd/system/omarchy-tablet-vcu.service" \
  "$ROOT/etc/systemd/system/omarchy-tablet-vcu.service"
install -m 0644 "$REPO/rootfs/overlay/etc/udev/rules.d/71-omarchy-tablet-vcu-root-only.rules" \
  "$ROOT/etc/udev/rules.d/71-omarchy-tablet-vcu-root-only.rules"
systemctl --root="$ROOT" enable omarchy-tablet-vcu.service >/dev/null

# Prebuilt open-source GPU payload: panvk-fourfect (compositor/shell),
# panvk-apps (Chrome), shims, helper scripts, and active GPU env. Built
# natively from pinned Mesa + FourFect patches + signalled-export patch;
# contains no proprietary vendor code. Verified by SHA-256 before extraction.
GPU_TARBALL="$REPO/rootfs/prebuilt/omarchy-tablet-gpu.tar.gz"
EXPECTED_GPU_SHA=d2292fe65318c2b856a25ff5e77f37222e6f59033d4a00eb8438b214ca1616f4
ACTUAL_GPU_SHA=$(sha256sum "$GPU_TARBALL" | awk '{print $1}')
[[ $ACTUAL_GPU_SHA == $EXPECTED_GPU_SHA ]] || {
  echo "Prebuilt GPU tarball checksum mismatch" >&2
  exit 1
}
# The tarball's paths are relative to /opt/omarchy-tablet/gpu: shims, panvk-*
# drivers, compositor.env and enabled all live there. Older images extracted
# it one level up, leaving the LD_PRELOAD shims missing and forcing llvmpipe.
mkdir -p "$ROOT/opt/omarchy-tablet/gpu"
tar -xzf "$GPU_TARBALL" -C "$ROOT/opt/omarchy-tablet/gpu"
chown -R root:root "$ROOT/opt/omarchy-tablet/gpu"

# T1101 GPU compositor profile (Zink + PanVK). Prebuilt driver is active via
# compositor.env + enabled; delete those two files to fall back to llvmpipe.
install -D -m 0644 "$REPO/rootfs/onboard/50-t1101-gpu" \
  "$ROOT/home/hypr/.config/uwsm/env.d/50-t1101-gpu"
install -D -m 0644 "$REPO/rootfs/overlay/etc/systemd/user/wayland-wm@hyprland.desktop.service.d/50-t1101-gpu.conf" \
  "$ROOT/etc/systemd/user/wayland-wm@hyprland.desktop.service.d/50-t1101-gpu.conf"
install -m 0755 "$REPO/rootfs/onboard/gpu-app-env" "$ROOT/opt/omarchy-tablet/gpu/gpu-app-env"
install -m 0755 "$REPO/rootfs/onboard/app-env" "$ROOT/opt/omarchy-tablet/gpu/app-env"
install -D -m 0755 "$REPO/rootfs/onboard/browser/gpu-launcher" \
  "$ROOT/opt/omarchy-tablet/gpu/browser/gpu-launcher"
install -m 0755 "$REPO/rootfs/onboard/browser/software-gpu-launcher" \
  "$ROOT/opt/omarchy-tablet/gpu/browser/software-gpu-launcher"
install -m 0644 "$REPO/rootfs/onboard/gpu-compositor.env.example" \
  "$ROOT/opt/omarchy-tablet/gpu/compositor.env.example"
install -m 0755 "$REPO/rootfs/onboard/gpu-off.sh" "$ROOT/opt/omarchy-tablet/gpu/gpu-off.sh"
# Source for the compositor-only glFlush -> glFinish shim (compiled on tablet
# alongside the native PanVK build).
install -m 0644 "$REPO/rootfs/onboard/gl-finish.c" "$ROOT/opt/omarchy-tablet/gpu/gl-finish.c"
install -D -o 1001 -g 1001 -m 0644 "$REPO/rootfs/onboard/omarchy-autostart.lua" \
  "$ROOT/home/hypr/.config/default/hypr/autostart.lua"
chown -R 1001:1001 "$ROOT/home/hypr/.config/uwsm"

# T1101 has no physical keyboard: start the on-screen keyboard with the
# desktop session. It appears when a text field is focused.
A="$ROOT/home/hypr/.config/hypr/autostart.lua"
if [ -f "$A" ] && ! grep -q squeekboard "$A"; then
  printf '%s\n' 'o.launch_on_start("/opt/omarchy-tablet/start-osk.sh")' >>"$A"
fi

# Hall smart-cover watcher: turns the display off/on with the flip cover.
install -m 0755 "$REPO/rootfs/onboard/hall-cover.py" \
  "$ROOT/opt/omarchy-tablet/hall-cover.py"
if [ -f "$A" ] && ! grep -q hall-cover "$A"; then
  printf '%s\n' 'o.launch_on_start("/opt/omarchy-tablet/hall-cover.py")' >>"$A"
fi

# Three-finger horizontal swipe switches workspaces (left = previous, right = next).
# Watches mtk-tpd evdev directly since Hyprland's hl.gesture is touchpad-only.
install -m 0755 "$REPO/rootfs/onboard/three-finger-workspace.py" \
  "$ROOT/opt/omarchy-tablet/three-finger-workspace.py"
if [ -f "$A" ] && ! grep -q three-finger-workspace "$A"; then
  printf '%s\n' 'o.launch_on_start("/opt/omarchy-tablet/three-finger-workspace.py")' >>"$A"
fi

# Auto-rotate watcher (sc7a20_acc via /dev/hf_manager) and default-on marker.
install -m 0755 "$REPO/sensors/tablet-orientation" \
  "$ROOT/opt/omarchy-tablet/tablet-orientation"
install -d -o 1001 -g 1001 "$ROOT/home/hypr/.local/state/omarchy"
install -m 0644 -o 1001 -g 1001 /dev/null "$ROOT/home/hypr/.local/state/omarchy/tablet-autorotate"
if [ -f "$A" ] && ! grep -q 'tablet-orientation watch' "$A"; then
  printf '%s\n' 'o.launch_on_start("/opt/omarchy-tablet/tablet-orientation watch")' >>"$A"
fi

# Omarchy loads ~/.config/hypr/bindings.lua (Lua o.bind/o.rebind), not
# bindings.conf. Super+O toggles USB OTG host mode (boot stays in device mode
# so the 172.16.42.1 debug link is available; re-plug the USB device after
# toggling), Super+K toggles the on-screen keyboard, Super+R flips rotation.
F="$ROOT/home/hypr/.config/hypr/bindings.lua"
mkdir -p "$(dirname "$F")"
[ -f "$F" ] || printf '%s\n' '-- T1101 tablet keybindings' >"$F"
if ! grep -q otg-mode "$F"; then
  printf '%s\n' 'o.rebind("SUPER + O", "USB OTG host/device", "sudo -n /opt/omarchy-tablet/otg-mode.sh toggle")' >>"$F"
fi
if ! grep -q keyboard-toggle "$F"; then
  printf '%s\n' 'o.rebind("SUPER + K", "Toggle on-screen keyboard", "/opt/omarchy-tablet/keyboard-toggle.sh")' >>"$F"
fi
if ! grep -q tablet-orientation "$F"; then
  printf '%s\n' 'o.rebind("SUPER + R", "Flip display rotation", "/opt/omarchy-tablet/tablet-orientation flip")' >>"$F"
fi
chroot_target /usr/bin/chown -R hypr:hypr /home/hypr

# Log a precise package and release inventory for later audit.
install -d -m 0755 "$ROOT/var/lib/omarchy-tablet"
chroot_target /usr/bin/pacman -Q >"$ROOT/var/lib/omarchy-tablet/packages.txt"
OMARCHY_VERSION=$(chroot_target /usr/bin/pacman -Q omarchy | cut -d' ' -f2)
printf 'Omarchy %s / TECNO T1101\n' "$OMARCHY_VERSION" >"$ROOT/etc/omarchy-tablet-release"
chmod 0644 "$ROOT/etc/omarchy-tablet-release" "$ROOT/var/lib/omarchy-tablet/packages.txt"
echo "Configured T1101 root at $ROOT"
