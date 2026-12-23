#!/bin/sh
# Rollback to llvmpipe software rendering: disable GPU env and reboot.
rm -f /opt/omarchy-tablet/gpu/enabled /opt/omarchy-tablet/gpu/compositor.env
sync
systemctl reboot
