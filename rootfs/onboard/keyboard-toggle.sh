#!/bin/sh
# Toggle the T1101 on-screen keyboard on/off. While enabled it auto-shows on
# text fields; while disabled it is hidden and suppressed until toggled again.
set -u
export XDG_RUNTIME_DIR=/run/user/1001
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus
marker="$HOME/.local/state/omarchy/osk-disabled"
mkdir -p "${marker%/*}"
enabled=$(gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled 2>/dev/null)
if [ "$enabled" = "true" ]; then
  gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled false >/dev/null 2>&1 || true
  : >"$marker"
  gdbus call --session --dest sm.puri.OSK0 --object-path /sm/puri/OSK0 \
    --method sm.puri.OSK0.SetVisible false >/dev/null 2>&1 || true
else
  gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled true >/dev/null 2>&1 || true
  rm -f "$marker"
  gdbus call --session --dest sm.puri.OSK0 --object-path /sm/puri/OSK0 \
    --method sm.puri.OSK0.SetVisible true >/dev/null 2>&1 || true
fi
