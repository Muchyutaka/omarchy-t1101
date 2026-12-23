# Quarantined iPlay carryover

The following paths are retained **for reference only** from
`snowopsdev/omarchy-iplay50-mini-pro`. They belong to the Alldocube iPlay 50
mini Pro port and have **not** been validated for the TECNO T1101:

- `audio/`
- `gps/`
- `graphics/`
- `haptics/`
- `perf/`
- `power/`
- `sensors/`
- `shell-plugin/`
- `touch-ui/`
- `video/`
- `omarchy/`
- `initramfs/rescue/`

They are kept in place so the historical, explicitly marked **UNVERIFIED
CARRYOVER** notes in `docs/06`–`docs/13` still resolve. No active T1101 code
path reads them:

- `.github/workflows/{kernel,rootfs}.yml` do not reference them.
- `rootfs/build-rootfs.sh`, `rootfs/configure-rootfs.sh`, and
  `rootfs/make-rootfs-image.sh` install only `rootfs/onboard/`,
  `rootfs/overlay/`, `connectivity/`, and `initramfs/initramfs-src/`.
- `initramfs/rescue/` is an older raw-scratch bring-up prototype; the current
  stage0/stage1 chain lives in `initramfs/initramfs-src/` and `build-initramfs.py`.

Do not install these files on a T1101 or infer hardware support from their
prior-device measurements. Anything from them that is actually needed for the
T1101 must be re-audited and moved into an active directory deliberately.
