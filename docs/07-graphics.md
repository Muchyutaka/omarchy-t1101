# Master graphics implementation

Branch: `master` (vendor-kernel Omarchy). This is not the mainline display/GPU
port.

## Status

The installed system uses the vendor DRM/display stack and Mali kernel driver,
with Hyprland/Aquamarine on the Omarchy desktop. 60/90 Hz switching, backlight,
and the desktop shell are working per `docs/WORKING-STATE.md`; browser GPU and
PanVK work is experimental and lives under `graphics/`.

## Display/GPU stack

```text
LK initialises the panel and leaves a framebuffer
  -> vendor DRM/DSI/gate-IC modules (loaded from the Android vendor ramdisk)
  -> vendor Mali kbase + GED/QoS modules
  -> Hyprland/Aquamarine EGL/Wayland desktop
  -> optional experimental PanVK / browser GPU trials
```

The vendor modules come from the Android vendor/vendor_dlkm partitions and are
loaded by the initramfs/rootfs module lists. The kernel itself is the rebuilt
stock GKI 5.10.237, so the vendor display ABI is preserved.

## Files

| Path | Purpose |
| --- | --- |
| `rootfs/onboard/load-gpu.list` | Modules loaded for GPU/display support. |
| `rootfs/onboard/50-t1101-gpu` | Onboard GPU setup/profile helper. |
| `rootfs/onboard/gpu-off.sh`, `gpu-app-env`, `app-env` | GPU runtime toggles/environment. |
| `rootfs/onboard/browser/` | Browser GPU launcher and software fallback. |
| `omarchy/staged/` | Staged Omarchy/Hyprland configuration (Lua/QML, monitors, look/feel). |
| `graphics/panvk/` | PanVK source fetch/build patches and tablet test scripts. |
| `graphics/browser-gpu/` | Chromium GPU/ANGLE/Vulkan trial launchers and traces. |
| `graphics/shim/` | EGL/Aquamarine/DRM shim experiments. |
| `graphics/tests/` | GPU/EGL/framebuffer smoke and benchmark tools. |
| `graphics/profile/` | GPU boot-trial configs, environment, app profiles. |
| `docs/WORKING-STATE.md` | Current verified graphics/desktop status. |

## Build/deploy

- Kernel/vendor modules: use the normal master kernel/rootfs build and deploy
  process; do not replace vendor modules with mainline drivers.
- PanVK and browser experiments are opt-in scripts under `graphics/`; read the
  local READMEs and scripts before running them on the tablet.
- Desktop staging is applied by the Omarchy/rootfs scripts in `omarchy/`.

## Debugging

- `dmesg | grep -iE 'drm|mali|kbase|ged|dsi|panel'`
- `modetest`/DRM debug tools if available, plus Hyprland/Aquamarine logs.
- `graphics/tests/` contains minimal EGL/GPU/framebuffer tests.
- Historical notes: `archive/notes/gpu-research-2026-12.md`,
  `archive/iplay/docs/08-gpu.md`.

## Limitations

- Vendor display/GPU modules must match the exact GKI kernel ABI.
- PanVK/browser GPU paths are experimental; the desktop does not depend on
  them.
- Mainline display/GPU is disabled/deferred on the `mainline` branch.
