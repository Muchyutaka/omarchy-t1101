# Freebuff findings — GPU / hardware acceleration on T1101

Working notes. Newest at the bottom. All device commands use `tools/tablet`
with `TABLET_ADDRESS=192.168.1.130`.

## 2026-12-22 — state at start

Device (after reboot into Omarchy):

- `hyprland 0.57.2-12.1`, `aquamarine 0.16.0-1.4`, `mesa 1:26.3.1-3`.
- Desktop starts through `greetd` → `uwsm` → `/usr/bin/start-hyprland`
  (compiled watchdog binary) → `Hyprland --watchdog-fd 4`.
  There is **no** `omarchy-desktop.service` on this install.
- GPU marker absent (`/opt/omarchy-tablet/gpu/enabled` and
  `/run/tablet-gpu-trial` do not exist). Hyprland runs the software profile
  (llvmpipe), no `GALLIUM_*`/`LD_PRELOAD` in its environment.
- `/opt/omarchy-tablet/gpu/` holds only: `aq-primary-zink.c/.so`,
  `drm-no-cursor.c/.so`, `gpu-off.sh`, `panvk-fourfect/`.
  The old `start-hyprland` wrapper, `tablet-gpu-trial-env`, `app-env`,
  `gpu-app-env`, `zink-kopper-hw.so` are **not present**.
- `/dev/dri/` has only `card0` (no render node). `/dev/mali0` is 0666.
- Current Hyprland log is clean for llvmpipe: `CDRMRenderer(drm): Can't create
  renderer, no matching devices found` (once), then llvmpipe.

### Root cause of the Aquamarine 0.16 black screen / CPU spin

1. **`-Bsymbolic-functions` breaks the shim.** Aquamarine 0.16's
   `CMakeLists.txt` adds `-Wl,-Bsymbolic-functions` ("Bind our own calls to our
   own functions. Otherwise a host exporting a symbol with the same name would
   interpose it."). Confirmed on the tablet: in
   `CDRMBackend::updateSecondaryRendererState` the calls are direct `bl`
   instructions inside `libaquamarine.so`, not PLT calls. So
   `LD_PRELOAD=aq-primary-zink.so` can never intercept
   `updateSecondaryRendererState` / `shouldBlit` in 0.16. That is why no
   `[tablet] ... Skipping unused Aquamarine secondary renderer` lines showed
   up in the failed GPU boot and the old 0.15.1 shim approach does not work.
2. **Retry loop on single-GPU systems without a render node** (upstream issue
   hyprwm/aquamarine#370). In 0.16.0
   `updateSecondaryRendererState()` does: `if (!backend->ready ||
   !rendererRequired) return true; if (!primary) { ...; return initMgpu(); }`.
   On this tablet `primary` is null (single GPU), `rendererRequired` stays
   true (only evdi sets it false), and there is no render node, so
   `CDRMRenderer::attempt()` fails on every call and is retried on every
   commit (`applyCommit` → `updateSecondaryRendererState`). That is the EGL
   errors (`eglQueryDeviceStringEXT`, `eglCreateContext` EGL_BAD_MATCH) every
   frame and the load average ~12. `shouldBlit()` is `primary &&
   rendererRequired`, so the renderer it tries to create can never be used.
3. `glFlush → glFinish` shim is also an interposed symbol; Hyprland links
   libgallium directly, not affected by aquamarine's `-Bsymbolic`, but 0.57.2
   may or may not need it for Zink. Check later.

### Planned fix

- Build Aquamarine 0.16.0 (same version as packaged) with a small patch that
  stops the retry when there is no render node / no primary. Install it in
  place of `/usr/lib/libaquamarine.so` (backup original first). Keep the patch
  in this repo.
- Wire the GPU profile for Hyprland under UWSM (no `omarchy-desktop.service`):
  add a drop-in or wrapper that sources the Zink/PanVK environment
  (`VK_DRIVER_FILES` → panvk-fourfect, `GALLIUM_DRIVER=zink`,
  `GBM_ALWAYS_SOFTWARE=1`, `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1`,
  `PANVK_KBASE_USER_CACHE_SYNC=0`, `LD_PRELOAD` with `drm-no-cursor.so`),
  gated by the existing marker file. Back up every replaced file.

## 2026-12-22 — research phase (brief followed; no tablet changes)

- Repo baseline: `omarchy-t1101` on `master` (clean except this file).
- Wrote the research/decision report: `docs/14-gpu-research-2026-12.md`.
- Upstream fix confirmed: Aquamarine PR #522 (merged 2026-12-13) fixes
  issue #370 by making `initMgpu()` set `rendererRequired = false` and return
  `true` when the primary GPU has no renderer. It is in `main` only; the
  latest release is still v0.16.0 (2026-11-01), so no Arch package has it yet.
- Chosen route stays: vendor `mali_kbase` + `panvk-fourfect` + Zink, with the
  Aquamarine 0.16.0 backport and the profile re-installed. No kernel change.
- Live-install gaps found: `50-t1101-gpu` (UWSM env) lives only on the tablet;
  repo `omarchy/uwsm/20-tablet` still names the old
  `/opt/omarchy-tablet/aq-software-primary.so`; the old `app-env` /
  autostart separation (needed so Zink apps do not show black windows) is
  missing on the current install.
- Next step (needs user go-ahead): backport PR #522 hunk to v0.16.0, build
  (GitHub Actions preferred per brief; tablet build needs approval), back up
  and install, then test with marker + rollback.

## 2026-12-22 — first live GPU attempt and rollback

- Backed up `/usr/lib/libaquamarine.so.0.16.0` and the env file to
  `/opt/omarchy-tablet/backups/gpu-aquamarine-20261222-162146/`
  (original lib sha256 `d95f824e...a0cd51`).
- Built Aquamarine v0.16.0 with the PR #522 `initMgpu()` backport
  (`graphics/aquamarine/patches/aquamarine-0.16.0-no-renderer-retry.patch`)
  on the tablet; installed `hyprwayland-scanner` (build dependency, from the
  `extra` repo) to configure it. Build kept at `/home/hypr/src/aquamarine-0.16.0`.
- Installed the patched lib (sha256 `fef006bd...a1524`), enabled the GPU
  marker, and rebooted. The retry-loop warning did not appear (patch path
  worked), but **Hyprland 0.57.2 crashed with SIGSEGV on startup** right after
  the modeset (`Couldn't get the gamma_size prop`; crash report
  `/home/hypr/.cache/hyprland/hyprlandCrashReport4121.txt`). The log also
  shows `eglCreateContext ... EGL_BAD_MATCH: dri2_create_context` with Zink
  under Mesa 26.3.1. Cause not yet found; see `docs/14-gpu-research-2026-12.md`.
- **Display restored**: removed the GPU marker, restored the original
  `libaquamarine.so.0.16.0`, rebooted. Hyprland is back on llvmpipe (software).
- Next: find why EGL/Zink context creation fails for Hyprland on Mesa 26.3.1
  (test with `egl-smoke`/`egl-smoke gbm` under the GPU env first), and why
  the manual `uwsm stop` + `uwsm start` left greetd in a greeter crash loop.

## 2026-12-23 — Zink confirmed working; black-frame investigation

- Standalone EGL probes on the tablet with GPU env (`GALLIUM_DRIVER=zink`,
  `GBM_ALWAYS_SOFTWARE=1`, `panvk-fourfect` ICD) **PASS** on Mesa 26.3.1:
  - `/tmp/egl-smoke` (surfaceless and `gbm`): GLES 3.1,
    `zink Vulkan 1.3(Mali-G57 MC2 (MESA_PANVK))`, hardware shader draw +
    readback + transform feedback.
  - `/tmp/egl-versions`: GLES 3.2 FAIL (`0x3009`), 3.1/3.0/2.0 OK with all
    Aquamarine context attributes on both GBM and EGL_DEVICE platforms.
- Root cause of Aquamarine 0.16 rejecting the GPU: `eglDeviceFromDRMFD()`
  requires `EGL_DRM_DEVICE_FILE_EXT`; `mediatek-drm card0` has no render node,
  so `eglQueryDeviceStringEXT` fails and `CDRMRenderer::attempt` returns null.
  Upstream issues #370/#425/#467 and PR #406; Omarchy's
  `aquamarine-0001-gbm-egl-fallback.patch` explicitly targets display-only KMS
  with Venus/Zink (`xring_drm`, same shape as ours). Latest omarchy-pkgs master
  (`0.16.0-2.3`) has a hardened fallback that also terminates the private
  EGLDisplay properly.
- **Stock `omarchy/aquamarine 0.16.0-1.4` + GPU marker**: Hyprland did NOT
  crash; log shows `Using: OpenGL ES 3.1 Mesa 26.3.1-arch1.3`,
  `Renderer: zink Vulkan 1.3(Mali-G57 MC2 (MESA_PANVK))`,
  `libvulkan_panfrost` mapped 4×, `initMgpu` retry spam absent (163 log lines).
  **But** screen stayed black (backlight on), Hyprland idle at 0.6% CPU,
  GPU util 0%, `grim` hung waiting for a frame. No new crash report.
- Hypothesis: old `aq-primary-zink.so` `glFlush -> glFinish` shim (0.15.1-era)
  breaks frame presentation under Zink. Testing with only
  `drm-no-cursor.so` preloaded (env backed up to
  `/opt/omarchy-tablet/backups/gpu-aquamarine-20261222-162146/50-t1101-gpu.before-no-shim`).

## 2026-12-23 — HARDWARE ACCELERATION WORKING (persistent across reboot)

- Stock `omarchy/aquamarine 0.16.0-1.4` **works** with the GPU marker once the
  old 0.15.1 `aq-primary-zink.so` shim is removed from `LD_PRELOAD`.
  `CDRMRenderer` falls back to GBM EGL platform and creates
  `OpenGL ES 3.1 Mesa 26.3.1` / `zink Vulkan 1.3(Mali-G57 MC2 (MESA_PANVK))`;
  `libvulkan_panfrost` mapped 4× in Hyprland; no crash, no retry spam.
- Verified compositor paints via Zink: solid red background test filled screen;
  `foot` and `squeekboard` rendered correctly; after scoping env, full desktop
  (wallpaper, bar, dock, app windows) renders.
- Root cause of remaining black shell was **app environment inheritance**: UWSM
  propagates the compositor's env into the systemd user manager, so Quickshell
  inherited `GALLIUM_DRIVER=zink` and produced black Qt Quick wl_shm buffers
  (doc 08's known issue). Fix: compositor-only GPU env via
  `/etc/systemd/user/wayland-wm@hyprland.desktop.service.d/50-t1101-gpu.conf`
  (`EnvironmentFile=-/opt/omarchy-tablet/gpu/compositor.env`), plus
  `/home/hypr/.config/default/hypr/autostart.lua` overriding Omarchy 4.6.1's
  autostart to `systemctl --user unset-environment` the GPU vars and wrap each
  startup command in `/opt/omarchy-tablet/gpu/app-env` (llvmpipe for apps).
- GPU enable switch on tablet: `touch /opt/omarchy-tablet/gpu/enabled` plus
  `/opt/omarchy-tablet/gpu/compositor.env`. Rollback:
  `/opt/omarchy-tablet/gpu/gpu-off.sh` (removes both, reboots).
- Baked into rootfs (gated off until PanVK is installed): commit `c0f2920`.
- Diagnostic config restored: `looknfeel.lua` red background removed (backup
  `/opt/omarchy-tablet/backups/gpu-aquamarine-20261222-162146/looknfeel.lua.before-red`).

## 2026-12-23 — full hardware acceleration (shell + apps)

- fastfetch's `GPU:` line showed `llvmpipe` because terminals inherited the
  app profile (llvmpipe), while only Hyprland was on Zink/Mali.
- Built `/opt/omarchy-tablet/gpu/zink-kopper-hw.so` from
  `graphics/shim/zink-kopper-hw.c` (hides `LIBGL_ALWAYS_SOFTWARE` from
  `libgallium`, so Mesa EGL picks Zink's kopper Vulkan swapchain on Mali
  instead of black wl_shm copies).
- `gpu-app-env` sets `LIBGL_ALWAYS_SOFTWARE=1`,
  `MESA_LOADER_DRIVER_OVERRIDE=zink`, `GALLIUM_DRIVER=zink`,
  `PANVK_KBASE_DRI3=1`, `panvk-fourfect` ICD and
  `LD_PRELOAD=zink-kopper-hw.so:drm-no-cursor.so`.
- Tested Quickshell under `gpu-app-env`: renders perfectly, maps
  `panvk-fourfect` + `zink-kopper-hw.so`, no llvmpipe.
- Made it persistent: `app-env` delegates to `gpu-app-env` when the marker is
  enabled; `autostart.lua` clears compositor-only vars from the user manager,
  then imports the GPU app env so terminals/dock launches inherit it.
- Verified after reboot: `fastfetch -s gpu` → **Mali-G57 MC2**, Quickshell on
  panvk + kopper, full desktop renders (screenshot `work/full-gpu2.png`).
- Chrome GPU process kept on llvmpipe via `--gpu-launcher` =
  `/opt/omarchy-tablet/gpu/browser/software-gpu-launcher` until the
  `panvk-apps` signalled-export fence patch is built (doc 08).
- Baked into rootfs: commit `3c83d1e`.

## 2026-12-23 — graphical corruption during motion: fence root cause

- Symptom: idle desktop renders fine; moving windows, scrolling and animations
  show split/displaced/partly updated image regions.
- Hyprland log shows continuous
  `[EGL] Command eglDupNativeFenceFDANDROID errored out with EGL_BAD_PARAMETER
  (0x12300)` — exactly the PanVK kbase signalled-fence bug documented in
  `docs/08-gpu.md`: when GPU work has already finished, PanVK's CPU sync-fd
  export returns `-1` (spec-legal), which Mesa EGL treats as failure. Without
  a valid native fence, frames are presented before GPU work completes →
  partial/corrupt frames during motion.
- Fix: `graphics/panvk/patches/panvk-kbase-signalled-export.patch` applied to
  `/home/hypr/src/panvk-kbase` (applies cleanly), incremental rebuild of
  `panvk-fourfect`, backup of old `libvulkan_panfrost.so` in
  `/opt/omarchy-tablet/backups/gpu-aquamarine-20261222-162146/`, install and
  reboot. To be verified after rebuild.

## 2026-12-23 — motion corruption fixed (two causes)

User confirmed scrolling in terminal and YouTube still showed split/displaced
regions after the fence patch. Second root cause: Hyprland 0.57 on the
display-only mediatek node misclassifies the Zink software-EGL path and calls
`glFlush` instead of `glFinish`, so partly rasterised frames reach the panel
(doc 08's known issue).

Fix: minimal `rootfs/onboard/gl-finish.c` (`LD_PRELOAD` for Hyprland only,
`TABLET_FINISH_SOFTWARE_FRAMES=1`) that turns `glFlush` into the real
`glFinish` for process `Hyprland`. No Aquamarine symbol hooks (0.16 is built
with `-Bsymbolic-functions`). Added to `/opt/omarchy-tablet/gpu/compositor.env`
alongside `drm-no-cursor.so`, compiled to `/opt/omarchy-tablet/gpu/gl-finish.so`.
Backed up previous `compositor.env` in
`/opt/omarchy-tablet/backups/gpu-aquamarine-20261222-162146/compositor.env.before-gl-finish`.

User confirmed: **no screen artifacts in terminal or YouTube**. Verified
`gl-finish.so` + `panvk-fourfect` mapped in Hyprland, `TABLET_FINISH_SOFTWARE_FRAMES=1`,
zero `eglDupNativeFenceFDANDROID` errors. Both fixes (PanVK signalled-export
patch + Hyprland glFinish shim) are required together.

## 2026-12-23 — performance with visuals intact

- User wants no artifacts AND no visual features disabled (blur/animations on).
- Research (Hyprland `Renderer.cpp`, PR #16343, doc 08/09): `glFinish` is
  unavoidable on this kernel without explicit sync because `mediatek_drm`
  lacks `DRIVER_SYNCOBJ_TIMELINE` and clients don't use explicit fences
  (Chromium requires kernel 6.11). So the real fix is reducing GPU/CPU work
  per frame and moving Chrome off llvmpipe.
- `PANVK_KBASE_DRI3=1` on the compositor is **BROKEN**: it caused a DSI
  `mtk_dsi_start_vdo_mode` / `select_cv: reset eoc & cv param` loop and blank
  panel. Removed from both `compositor.env` and `gpu-app-env`; do not re-add.
- Restored `looknfeel.lua` to pre-perf version: **blur and animations ON**.
- Built `panvk-apps` from the same patched source (signalled-export patch) by
  reconfiguring meson prefix to `/opt/omarchy-tablet/gpu/panvk-apps` and
  `meson install --no-rebuild`; fixed generated ICD `library_path` to point
  at `panvk-apps/lib/libvulkan_panfrost.so`.
- Chrome now uses `--gpu-launcher=/opt/omarchy-tablet/gpu/browser/gpu-launcher`
  with `panvk-apps` ICD + `--enable-gpu-rasterization --use-gl=angle
  --use-angle=gles-egl --ignore-gpu-blocklist --no-unsandboxed-zygote`.
  Verified `type=gpu-process` maps `panvk-apps/lib/libvulkan_panfrost.so`,
  no llvmpipe, Chrome window renders cleanly (screenshot `work/chrome-gpu.png`).
- 90Hz mode caused DSI instability after DRI3; panel set back to native 60Hz
  (backup `monitors.settings.90hz`).

## 2026-12-23 — auto-rotate

- `tablet-orientation watch` was already running as `hypr` and reading live
  `sc7a20_acc` via `/dev/hf_manager`; only the `tablet-autorotate` marker was
  missing (auto was off).
- Enabled with `/opt/omarchy-tablet/tablet-orientation auto` as `hypr`.
- User physically confirmed auto-rotate works (display + touch alignment).
- Enabled by default in rootfs (`2ece10b`, `docs/WORKING-STATE.md` updated).

## Backups made

- `/opt/omarchy-tablet/backups/gpu-aquamarine-20261222-162146/`: original
  `libaquamarine.so.0.16.0`, `50-t1101-gpu`, `gpu-off.sh`, `SHA256SUMS`.
- `/home/hypr/src/aquamarine-patches/aquamarine-0.16.0-no-renderer-retry.patch`
  (same as repo copy).
