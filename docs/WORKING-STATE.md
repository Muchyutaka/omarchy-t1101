# T1101 Linux — current working state (2026-12-26)

Known-good state after hardware bring-up. This is a snapshot; see the open
items at the end for what is still unverified.

## Flash state

Main was selected in Morpheus (`fastboot oem rom list` showed `1: Main, active`,
slot `a`) before flashing. With Main active, the normal partition names belong
to Main and ROM 2 is parked as `r2_*`.

Written to Main:

- `userdata` — `rootfs.sparse.img` (16 GiB ext4 image, grown to fill the
  ~100 GB partition)
- `boot_a` — `boot-linux.img` (rebuilt GKI 5.10.237 with the stage0 initramfs)

`init_boot_b` was left zeroed. All other partitions, including every `m2_*` /
`r2_*` partition, `super`, `vendor_boot`, `dtbo`, `vbmeta`, `metadata`, LK,
preloader, and shared firmware partitions, remain untouched. ROM 2
still boots normally.

## Hardware status

| Item | State | Notes |
|---|---|---|
| Boot chain | Works | GKI kernel, stage0, systemd, and the Omarchy desktop come up |
| USB debug gadget | Works | Tablet `172.16.42.1`, host `172.16.42.2` |
| Display | Works | 1920x1200 at 90 Hz (60 Hz toggle works via DPMS-cycle wrapper), native rotation; backlight (LED-class `lcd-backlight`), brightness slider in the Display panel, and buttons work |
| Touch | Works | Requires the vendor firmware bind in `hw-up.sh` |
| Wi-Fi | Works | `wlan0` connects and routes traffic |
| Bluetooth | Works | Pairs and plays stereo to a soundcore R50i |
| Internal speakers | Works | Stereo via the vendor Playback_3/DL3 route: DL3 feeds DACL/DACR, LOL Mux `Playback` + RCV Mux `Dual Voice Playback` to Ext_Speaker_Amp; both Awinic PA pairs in `Music`; LINEOUT and RCV analog gains at 10; left/right tones verified in matching speakers |
| On-screen keyboard | Works | squeekboard 1.43.1 auto-shows on text fields; fcitx5 masked; Super+K enables/disables it; OTG cable mode changes no longer suppress it |
| Lock screen | Works | PAM config created; desktop user has a password |
| Root SSH | Works | Password access over USB gadget or Wi-Fi (default password `admin`) |
| USB mouse | Works | Uses software cursor (`no_hardware_cursors=true`) to avoid a MediaTek cursor-plane bug |
| OTG host | Works | `otg-auto.service` switches to host on `USB-HOST=1` and back to device when unplugged; Super+O (via the narrow sudoers rule for `otg-mode.sh`) toggles manually and sets `/run/omarchy-tablet/otg-manual`; clear with `sudo /opt/omarchy-tablet/otg-mode.sh clear` |
| Auto-rotation | Works | `tablet-orientation` reads `sc7a20_acc` through `hf_manager`; Super+R flips manually |
| Hall smart cover | Works | `hall-cover.py` reads `hall_1` (`/dev/input/event5`, 24-byte `<QQHHI` evdev); `0xFD DOWN` turns the screen off, `0xFC DOWN` turns it on |
| Three-finger swipe | Works | `three-finger-workspace.py` reads `mtk-tpd` (`/dev/input/event4`); swipe left/right switches workspace with rotation-aware direction |
| Battery reporting | Works | `fgd-kernel-mode` enables the in-kernel GM3.0 gauge; percentage/energy/rate reported. UPower prefers the gauge's live coulomb SOC (`info_con0_soc`) when the kernel UI SOC is stale. |
| Battery icon and capacity | Works | Patched `upowerd` 1.91.5 reports `fully-charged` when the charger terminates, fixes the 10× small design capacity, and honors `UPowerIgnore` so the fake `tran-auto-test` battery and always-online `mtk-*` supplies no longer confuse the icon. Nominal 3.85 V gives 8 Ah × 3.85 V = 30.8 Wh. |
| GPU compositor | Works | Hyprland uses Zink + PanVK on Mali-G57 MC2; light blur (`passes=1, size=2`) and animations enabled |
| Chromium GPU | Works | Arch Chromium GPU process runs on the `panvk-apps` ICD with ANGLE/GLES-EGL and GPU rasterization |
| Video decode | Works | Arch Chromium plays YouTube with H.264 software decode (`FFmpegVideoDecoder`) using the YouTube H.264 extension. The native MediaTek VCU runtime stays installed and active, but browser access is locked (`browser-enabled` absent, `/dev/video0` root-only) because the guarded hardware path hit decode ACK timeouts and stalled playback. Google Chrome is VA-API only and Firefox has no V4L2 stateful decoder, so both also fall back to software. |
| YouTube reliability | Works | YouTube's SABR PO-token attestation rejects playback around 0:45 when the browser runs in UTC. A NetworkManager dispatcher sets the timezone from IP geolocation on connection up (`Asia/Jakarta` here), and keeps a manually chosen timezone. |
| Vendor modules | Works | 84 modules load without failures |
| Rootfs grow | Works | First boot expands ext4 to the full `userdata` partition |

Not available or unverified:

- Suspend/resume and camera.
- On-screen boot logs (enabling `CONFIG_FB` / framebuffer console changed 46
  DRM/backlight symbol CRCs and broke the vendor ABI; reverted).
- Battery health/current accuracy beyond the kernel GM3.0 estimate (NVRAM
  calibration daemon is absent, so the gauge runs in fallback mode).
- Chromium VCU hardware H.264 decode: the runtime and guarded module are
  still installed, but browser access is disabled because the hardware path
  stalled/failed on YouTube.

## Fixes baked into the rootfs build

These are applied by `rootfs/configure-rootfs.sh` and should be present in
fresh images:

- `/vendor/firmware` bind-mounted read-only at `/lib/firmware/updates` in
  `hw-up.sh`, so `request_firmware()` finds touch and amplifier firmware.
- NetworkManager dispatcher `91-omarchy-timezone` sets the timezone from IP
  geolocation on connection up; UTC breaks YouTube playback around 0:45 via
  SABR PO-token attestation. A manual timezone choice is preserved.
- `/usr/local/bin/scrcpy` defaults to SDL's Vulkan renderer; the OpenGL/Zink
  path renders at ~16-22 fps, Vulkan at ~40-56 fps with software H.264 decode.
- Wi-Fi bring-up runs once; Bluetooth runs only after Wi-Fi succeeds. A second
  WMT `SOC_HW_INIT` panics the kernel in `wmt_drv`.
- `omarchy-hw.service` no longer orders after `local-fs.target`.
- Lock-screen PAM config (`omarchy-apply-lock`).
- `fgd-kernel-mode` binary and service enabled.
- Patched `upowerd` uses the GM3.0 coulomb SOC instead of a stale kernel UI
  SOC; the vendor fake battery and always-online `mtk-*` supplies are hidden
  from UPower via `UPowerIgnore`.
- Patched `upowerd` 1.91.5 (`rootfs/prebuilt/upowerd-patched`, SHA-256 checked)
  built from `rootfs/upower/upower-t1101.patch`.
- `rootfs/overlay/etc/udev/rules.d/99-t1101-upower.rules`.
- `omarchy-battery-status` skip for `battery_tran_auto_test`.
- `omarchy-hw-display` fallback to `/sys/class/leds/lcd-backlight` so the Display panel brightness slider and brightness keys work.
- T1101 ALSA UCM and WirePlumber configs from `rootfs/audio/`.
- `monitors.lua` (90 Hz, scale 1.5, tablet rotation), `t1101-monitor-resolution`
  (DPMS-cycle wrapper so the display panel's 60/90 Hz toggle stays readable),
  Chrome GPU flags, and prebuilt open-source GPU payload.
- `tablet-orientation`, `hall-cover.py`, `three-finger-workspace.py`, and
  `start-osk.sh`.
- `fcitx5` user unit masked in `/etc/systemd/user` so Squeekboard receives
  text-focus events and auto-shows/hides with text fields.
- Native MediaTek VCU video runtime (`rootfs/onboard/video/`): VCU supervisor
  and access gate, udev root-only rule, systemd unit, guarded DMABUF-only
  decoder staging from the stock module, bridge/probe build, YouTube H.264
  extension, and GPU launcher bridge preload. Arch Chromium is the default
  browser; Google Chrome remains installed but falls back to software.
- Light compositor blur (`passes=1, size=2`) in `looknfeel.lua`, reapplied by
  `t1101.lua` after Omarchy's toggle modules so glassy dock/window toggles do
  not restore the heavier 2-pass size-4 default.
- Default password `admin` for `root` (SSH) and `hypr` (desktop/sudo) on fresh
  images; change both after first login.

## GPU stack

The compositor uses a private PanVK build (`panvk-fourfect`) plus a
`glFlush -> glFinish` shim in `compositor.env`. A signalled-export fence patch
is applied to PanVK/kbase; no `eglDupNativeFenceFDANDROID` errors remain in the
Hyprland log. Chrome uses a separate `panvk-apps` ICD and GPU launcher.

`omarchy/staged/looknfeel.lua` keeps blur enabled in its lightest tested form
(`passes=1, size=2`): on Mesa 26.3.1 / Hyprland 0.57.2, Omarchy's 2-pass
size-4 blur dominated compositor GPU time (`framebench` ~12 fps,
`egl-wayland-test` ~16 fps); blur off gives ~45-49 / ~31-33 fps, and the light
1-pass setting is the user-chosen compromise (~13-17 / ~18-20 fps).
Animations off and scale 1/2 gave no consistent gain.
`tablet-touch-boost.service` raises both CPU clusters' minimum frequency while
the touchscreen is active for faster first frames. The ~12 idle load average is
D-state vendor kernel threads, not CPU contention.

Rollback: `/opt/omarchy-tablet/gpu/gpu-off.sh` removes the active GPU profile
and reboots. The previous driver/config backup is in
`/opt/omarchy-tablet/backups/gpu-aquamarine-20261222-162146/`.
Disable blur with `hyprctl eval "hl.config({decoration={blur={enabled=false}}})"`
and update `~/.config/hypr/looknfeel.lua` (backup:
`looknfeel.lua.bak-light-blur-20261224`). For video decode rollback, remove
`/opt/omarchy-tablet/video/browser-enabled`, run
`/opt/omarchy-tablet/video/runtime/browser-access.py --lock`, and disable
`omarchy-tablet-vcu.service`. Disable touch boost with
`systemctl disable --now tablet-touch-boost`.

Do not re-add `PANVK_KBASE_DRI3=1`; it causes the DSI blank-panel loop. The
panel runs at 90 Hz (60 Hz backup on the live tablet:
`monitors.lua.bak-60hz-20261226-091653`). Live 60/90 Hz switches from the
Display panel go through `/usr/local/bin/omarchy-hyprland-monitor-resolution`,
which briefly blanks the panel around the vendor DSI re-init.

## Rollback to Android

With Main active in fastboot:

```sh
fastboot flash boot_a /home/yutaka/t1101linux/work/preflight-main/m2_boot.img
```

`m2_boot.img` is Main's original boot image captured while ROM 2 was active
(`m` means Main). Restoring Android's `userdata` requires a factory reset from
TECNO recovery with Main active. Never wipe from ROM 2.

## Open items

- Verify first boot of a fresh rootfs image with all fixes built in.
- Suspend/resume testing.
- Camera support.
- First-boot verification of the VCU video runtime on a freshly flashed image.
