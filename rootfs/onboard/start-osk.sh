#!/bin/sh
# Start squeekboard with a US input source configured.
# On Hyprland 0.57, squeekboard auto-shows on text-field focus only when
# org.gnome.desktop.input-sources has at least one layout; an empty list makes
# it bind D-Bus but never auto-show.
set -u
export XDG_RUNTIME_DIR=/run/user/1001
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus
mkdir -p "$HOME/.local/state/omarchy"
if [ -e "$HOME/.local/state/omarchy/osk-disabled" ]; then
  gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled false
else
  gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled true
fi
gsettings set org.gnome.desktop.input-sources sources "[('xkb','us')]"
exec squeekboard
