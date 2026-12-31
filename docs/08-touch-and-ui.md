# Master touch and UI implementation

Branch: `master` (vendor-kernel Omarchy).

## Status

Touch, on-screen keyboard, touch gestures and the tablet UI are handled by the
vendor touch module plus Omarchy userspace helpers. The authoritative feature
matrix is `docs/WORKING-STATE.md`.

## Stack

```text
vendor touch controller driver/module
  -> evdev/libinput
  -> Hyprland/Aquamarine input
  -> Omarchy tablet QML/Lua UI
  -> OSK (fcitx5 / tablet keyboard helpers)
  -> optional touch boost / gestures / screenshot helpers
```

## Files

| Path | Purpose |
| --- | --- |
| `rootfs/onboard/load-touch.list` | Touch-related vendor modules. |
| `rootfs/onboard/tablet-touch-boost`, `rootfs/overlay/etc/systemd/system/tablet-touch-boost.service` | Touch latency boost helper/service. |
| `rootfs/onboard/start-osk.sh` | Starts the on-screen keyboard. |
| `rootfs/onboard/keyboard-toggle.sh` | Toggles the OSK. |
| `rootfs/onboard/three-finger-workspace.py` | Three-finger workspace gesture. |
| `rootfs/onboard/power-vol-screenshot.py` | Power+volume screenshot helper. |
| `rootfs/onboard/scrcpy` | Scrcpy helper for the tablet. |
| `omarchy/staged/TabletButton.qml`, `t1101.lua`, `looknfeel.lua`, `shell.toml` | Tablet UI/shell staging. |
| `omarchy/systemd/omarchy-desktop.service` | Desktop startup unit. |
| `archive/iplay/touch-ui/`, `archive/iplay/shell-plugin/` | Historical touch-shell experiments. |

## Implementation notes

- The vendor touch driver is loaded from the Android vendor module set; master
  does not use a mainline Jadard/SPI driver.
- The OSK is started/toggled by userspace helpers; it is not a kernel feature.
- Touch boost changes scheduling/boost policy, not the touch driver.
- Hyprland input mapping and tablet-specific keybindings are staged under
  `omarchy/`.

## Debugging

- Check `libinput list-devices`, `evtest`, and `dmesg` for the touch device.
- Check the OSK process/service and Hyprland logs.
- Use `scrcpy` only over the documented debug link; do not expose it to
  untrusted networks.

## Limitations

- Mainline touch is not enabled; it requires a Jadard SPI0 driver and DTS work
  on the `mainline` branch.
- Historical iPlay touch UI code under `archive/` is reference-only.
