#!/bin/sh
# Toggle the T1101 on-screen keyboard via squeekboard's D-Bus interface.
set -u
DBUS=unix:path=/run/user/1001/bus
export XDG_RUNTIME_DIR=/run/user/1001
export DBUS_SESSION_BUS_ADDRESS=$DBUS
vis=$(gdbus call --session --dest sm.puri.OSK0 --object-path /sm/puri/OSK0 \
  --method org.freedesktop.DBus.Properties.Get sm.puri.OSK0 Visible 2>/dev/null | tr -cd 'tf')
if [ "$vis" = true ]; then
  gdbus call --session --dest sm.puri.OSK0 --object-path /sm/puri/OSK0 \
    --method sm.puri.OSK0.SetVisible false >/dev/null 2>&1
else
  gdbus call --session --dest sm.puri.OSK0 --object-path /sm/puri/OSK0 \
    --method sm.puri.OSK0.SetVisible true >/dev/null 2>&1
fi
