# 14 — GPU stack research and decision (2026-12-22)

Scope: hardware acceleration for Hyprland on TECNO MegaPad 11 (T1101) after the
installed stack moved from the verified 2026-10/11 versions to
Hyprland 0.57.2 / Aquamarine 0.16.0 / Mesa 26.3.1. This phase was read-only:
no file on the tablet was changed, no package was installed, nothing was
flashed, and no workflow was run.

Labels used below: **verified** (seen on this tablet or in primary source),
**provisional** (strong evidence, not re-checked now), **hypothesis**,
**unknown**.

## 1. Baseline (Phase 0)

- Repo root: `omarchy-t1101/` (git repo; remote
  `https://github.com/Muchyutaka/omarchy-t1101.git`). At start:
  `## master...origin/master`, one untracked file `freebufffindings.md`, no
  local diffs.
- `kernel/`: pinned stock GKI 5.10.237 build script, stock config, tiny
  `omarchy-t1101.config` (DEVTMPFS, DEVTMPFS_MOUNT, FHANDLE, AUTOFS_FS, VT,
  PID_NS, USER_NS only), ABI/symbol oracle, GitHub Actions workflow
  `.github/workflows/kernel.yml` (`workflow_dispatch` only).
- `rootfs/`: Arch Linux ARM + Omarchy 4.6.1 image build (`rootfs.yml`),
  onboard scripts including `load-gpu.list`.
- `graphics/`: PanVK source fetch/build scripts and Two patches, shims
  (`drm-no-cursor.c`, `aq-primary-zink.c`, `aq-software-primary.c`,
  `zink-kopper-hw.c`), tests, and the older `profile/` scripts.
  `graphics/README.md` is the source index. `graphics/historical/` holds
  retired material.
- `docs/08-gpu.md` describes the earlier verified GPU stack in detail. It
  carries an "UNVERIFIED CARRYOVER" banner, but its core hardware and driver
  facts match what was independently seen on this tablet (see below), and the
  old `/opt/omarchy-tablet/gpu/` files are present on it. Its performance
  claims apply to the old package versions only.
- `docs/09-video-decoding.md` and `docs/WORKING-STATE.md` cover the
  independent VDEC path and the current boot state.
- `.github/workflows/` has `kernel.yml`, `rootfs.yml`, `helpers.yml`, all
  manual dispatch.

## 2. Hardware and kernel facts

| Item | Value | Label | Evidence |
|---|---|---|---|
| GPU | ARM Mali-G57 MC2, Valhall, r0p1, GPU info `0x9093` | provisional (seen by project on this tablet) | `docs/08-gpu.md` "GPU and kernel"; PanVK enumerates vendor `0x13b5`, device `0x90930010` |
| GPU kernel driver | Vendor `mali_kbase` `r32p1-01eac0`, UK version 11.31, loaded as vendor module on stock GKI 5.10.237 | provisional | `docs/08-gpu.md`, `docs/02-kernel.md`; `/dev/mali0` present and 0666 on the tablet |
| DRM display device | `mediatek-drm` `/dev/dri/card0`, **no render node** | verified on tablet | earlier session: `/dev/dri` has only `card0`; `docs/08-gpu.md` |
| Job interface | Job Manager (JM), not CSF | provisional | PanVK "kbase" backend path; `docs/08-gpu.md` says GPU is Job Manager |
| Firmware / DT | Handled by vendor modules and vendor DT; this project needs no firmware or DT change for GPU | provisional | `docs/08-gpu.md` "Prerequisites": no kernel, boot or firmware change needed |

The earlier opencode session and the `docs/08-gpu.md` text agree, and the
tablet still has the vendor kbase node. This phase did not rerun `dmesg` or
`drm_info` because the brief limits device interaction; a user-run read-only
check is listed in the test plan.

### Kernel strategy conclusions

- Upstream `panfrost`/`panthor` do **not** drive this device: they bind to
  their own DRM drivers (upstream panfrost is JM, panthor is CSF), not to
  MediaTek's vendor `mali_kbase`. Backporting panfrost into the 5.10 GKI tree
  would need a new KMS/DRM device and DT changes, would lose the working
  display path, and brings no proven gain. **Do not do this.**
- The vendor `mali_kbase` already works. No kernel change is needed for 3D
  acceleration. The stock kernel config is intentionally tiny; keep it.
- The `mali_kbase` + PanVK kbase fork path is the only one with documented,
  working results on this tablet (`docs/08-gpu.md`).

## 3. Userspace facts and the current regression

Verified working stack (2026-10/11, `docs/08-gpu.md`):

- Hyprland 0.56.2, Aquamarine 0.15.1, system Mesa 26.2.5 (provides Zink).
- Private PanVK build with a kbase backend at
  `/opt/omarchy-tablet/gpu/panvk-fourfect` (Mesa `feeadb5f`, Noysz/panvk-g99-jm
  patches + `graphics/panvk/patches/fourfect-kbase-only-build.patch`), selected
  with `VK_DRIVER_FILES`. `GALLIUM_DRIVER=zink` renders OpenGL ES through it.
- `GBM_ALWAYS_SOFTWARE=1`: no render node, so buffers come from Mesa's
  `kms_swrast` GBM on `card0`; the GPU does the rendering.
- `LD_PRELOAD=/opt/omarchy-tablet/gpu/drm-no-cursor.so:...`: the vendor
  `DRM_IOCTL_MODE_CURSOR` resets the tablet, so hardware cursors must stay off.
- App separation: compositor uses Zink, but Wayland apps that draw directly
  with Zink need `app-env`/`gpu-app-env` (kopper) or they show black windows
  (`docs/08-gpu.md` "Applications and Chromium on the GPU"). This was a solved
  problem on the old stack and is **lost** on the current install because the
  old `app-env`, `gpu-app-env`, `omarchy-autostart.lua` and `apps-gpu` marker
  are not present on the tablet.

Current installed stack (earlier session, `freebufffindings.md`):

- `hyprland 0.57.2-12.1`, `aquamarine 0.16.0-1.4`, `mesa 1:26.3.1-3`.
- GPU env is in `/home/hypr/.config/uwsm/env.d/50-t1101-gpu`, gated by
  `/opt/omarchy-tablet/gpu/enabled`. It sets Zink/PanVK variables, the
  `panvk-fourfect` ICD and preloads `drm-no-cursor.so` + `aq-primary-zink.so`.
- Desktop starts through `greetd` → `uwsm` → `/usr/bin/start-hyprland` →
  `Hyprland --watchdog-fd 4` (no `omarchy-desktop.service`).
- `/opt/omarchy-tablet/gpu/` has `panvk-fourfect/`, `gpu-off.sh`,
  `drm-no-cursor.so`, `aq-primary-zink.so` (sources beside them).

### Why the GPU attempt fails on 0.16.0 (verified on tablet + upstream source)

1. **`-Bsymbolic-functions` blocks the shim.** Aquamarine 0.16.0 links with
   `-Wl,-Bsymbolic-functions`, so its own calls to
   `updateSecondaryRendererState`/`shouldBlit` are direct, not via PLT.
   `LD_PRELOAD` cannot interpose them. Seen in the tablet disassembly of
   `libaquamarine.so`. The 0.15.1 shim approach is dead on 0.16.
2. **Renderer retry loop with no render node** (upstream
   [issue #370](https://github.com/hyprwm/aquamarine/issues/370), also
   [#425](https://github.com/hyprwm/aquamarine/issues/425) and the older
   [#294](https://github.com/hyprwm/aquamarine/issues/294)). In
   [v0.16.0 `DRM.cpp`](https://github.com/hyprwm/aquamarine/blob/v0.16.0/src/backend/drm/DRM.cpp),
   `updateSecondaryRendererState()` calls `initMgpu()` when `primary` is null
   (single GPU) until a renderer exists. `initMgpu()` calls
   `CDRMRenderer::attempt()` on `card0`; Mesa has no EGL device for a
   render-node-less KMS-only driver, so it fails. The failure is not cached,
   so it repeats on every commit (`applyCommit`). `shouldBlit()` is
   `primary && rendererRequired`, so that renderer can never be used anyway.
   This is the repeated `eglQueryDeviceStringEXT ... EGL_BAD_PARAMETER`,
   `eglCreateContext ... EGL_BAD_MATCH`, `Can't create renderer`, and load
   average ~12.
3. **Fixed upstream, not released.** PR
   [#522](https://github.com/hyprwm/aquamarine/pull/522) ("A bunch of
   correctness fixes", merged 2026-12-13, lists "Fixes #370") adds this in
   `initMgpu()`:

   ```cpp
   if (!rendererState.renderer) {
       if (!primary) {
           // the primary only uses its renderer as an optional blit helper, don't retry on every commit
           backend->log(AQ_LOG_WARNING, std::format("drm: initMgpu: no renderer for primary {}, continuing without one", gpu->path));
           rendererRequired        = false;
           rendererState.allocator = nullptr;
           return true;
       }
       backend->log(AQ_LOG_ERROR, "drm: initMgpu: no renderer");
       return false;
   }
   ```

   The latest Aquamarine release is still v0.16.0 (2026-11-01), so Arch
   packages do not contain it yet. **unknown:** what Arch Linux ARM
   `aquamarine 0.16.0-1.4` changed over the tag (pkgrel 4); the installed
   binary matches the 0.16.0 symbols and the loop is present.
4. **Other 0.16/0.57 items, not yet checked:** whether `glFlush -> glFinish`
   (`TABLET_FINISH_SOFTWARE_FRAMES=1`, `aq-primary-zink.so`) still works
   against Hyprland 0.57.2; whether 0.57.2 still misclassifies `mediatek` as
   software; whether Mesa 26.3.1's Zink + `kms_swrast` GBM still behaves as
   in 26.2.5; whether the 0.16.0 `-Bsymbolic-functions` patch is present in
   the Arch build (the shim failure shows it is). **hypothesis:** once the
   retry is gone, Zink on `panvk-fourfect` will work as before; needs the
   device test in section 6.

## 4. Strategy comparison

| # | Strategy | Verdict | Reason |
|---|---|---|---|
| 1 | Upstream kernel Panfrost/Panthor + Mesa | Rejected | No support for vendor `mali_kbase`; panthor needs CSF; would lose working display/kbase. |
| 2 | Backport upstream driver into GKI 5.10.237 | Rejected | Not needed (vendor kbase works); high ABI/DT risk; no gain. |
| 3 | Vendor `mali_kbase` + PanVK kbase fork + Mesa Zink + patched Aquamarine | **Chosen** | Already proven on this tablet; only a small Aquamarine backport and profile re-install are missing. |
| 4 | Android vendor EGL/GLES on Arch | Rejected | Bionic/gralloc/HAL dependencies; not a native Mesa/GBM/Wayland path. |
| 5 | No viable path | Not applicable | Strategy 3 has device evidence. |

## 5. Minimal change set for strategy 3

1. **Backport the initMgpu hunk** from PR #522 onto Aquamarine v0.16.0. Keep
   the patch in the repo, e.g.
   `graphics/aquamarine/patches/aquamarine-0.16.0-no-renderer-retry.patch`.
   No ABI change; Hyprland 0.57.2 keeps using the same library.
2. **Build the patched library** for aarch64 without heavy local work:
   - Preferred per the brief: small GitHub Actions workflow (`workflow_dispatch`)
     that fetches v0.16.0, applies the patch, cross-builds with
     `aarch64-linux-gnu-gcc` or runs in an arm64 runner/container, and uploads
     the `.so` plus SHA-256. This needs a push of the workflow; not done.
   - Alternative (needs user approval, conflicts with brief rule 7): build on
     the tablet in `/home/hypr/src` as before.
   - Note: Arch's `-1.4` package may carry patches; rebuilding from the plain
     v0.16.0 tag could drop them. Compare with the archlinuxarm PKGBUILD first.
3. **Back up** `/usr/lib/libaquamarine.so` (and the env file and marker) before
   replacing.
4. **Align the profile with `docs/08-gpu.md`** for the new stack:
   - Keep `drm-no-cursor.so` mandatory; drop `aq-primary-zink.so` once the
     patch replaces its retry role (keep the `glFinish` behavior only if
     testing shows it is still needed).
   - Restore the app separation (`app-env`/`gpu-app-env` + autostart module)
     or keep apps on llvmpipe, otherwise RHI/GTK/Qt windows can be black.
   - Record the UWSM `env.d/50-t1101-gpu` file in the repo and reconcile it
     with `omarchy/uwsm/20-tablet`, which still names the old
     `/opt/omarchy-tablet/aq-software-primary.so`.
5. **Verify Mesa 26.3.1** still provides Zink and `kms_swrast` GBM on Arch
   Linux ARM, and the `/dev/dma_heap/system` `render`-group rule
   (`graphics/profile/99-tablet-gpu.rules`) is installed. `rootfs/configure-rootfs.sh`
   is the place to check for a permanent install.
6. **Vulkan** stays separate: PanVK is the Vulkan driver used by Zink, but
   conformance is "testing use only" (`docs/08-gpu.md`); no conformance claim.
7. **Video** stays separate: the VDEC path in `docs/09-video-decoding.md` is
   independent of this work and is not changed.

## 6. Tablet test plan (user-run; read-only checks unless stated)

Prerequisite: a backup and rollback marker exist before any change.

1. **Kernel binding:** `dmesg | grep -i -E 'mali|kbase'` shows the vendor GPU
   driver; `ls -l /dev/mali0 /dev/dri`; `cat /sys/class/drm/card0/device/driver/module/version`
   (or `drm_info`) shows `mediatek-drm`, no render node.
2. **Userspace / real rendering (outside Hyprland first):**
   `eglinfo`/`es2_info` or the repo's `egl-smoke` from `graphics/tests/`
   under the GPU env must print
   `zink Vulkan 1.3(Mali-G57 MC2 (MESA_PANVK))` and `OpenGL ES 3.1 Mesa 26.3.1`,
   not `llvmpipe`/`swrast`.
3. **Hyprland:** start the session with the GPU marker, then check
   `/run/user/1001/hypr/*/hyprland.log` for the renderer line, no repeating
   EGL errors, no `initMgpu: no renderer` spam; `uptime` load is normal;
   `grep libvulkan_panfrost /proc/$(pgrep -x Hyprland)/maps` succeeds.
4. **Real workload:** open apps, move windows, take a screenshot; check for
   black windows (app env issue) and flicker (glFinish issue). `hyprctl
   configerrors` empty, `systemctl --failed` empty.
5. **Vulkan separately:** `vulkaninfo --summary` with the GPU env (expect the
   PanVK device; note non-conformant warning).
6. **Video separately:** only if the VCU path is set up per doc 09; use
   `chrome://media-internals` (`V4L2VideoDecoder`), not a codec list.
7. **Rollback:** `/opt/omarchy-tablet/gpu/gpu-off.sh` removes the marker and
   restarts the software desktop; restore the backed-up
   `libaquamarine.so` if the patched library itself is at fault.

## 7. References

- Aquamarine issue #370: https://github.com/hyprwm/aquamarine/issues/370
- Aquamarine issue #425: https://github.com/hyprwm/aquamarine/issues/425
- Aquamarine PR #522 (merged 2026-12-13): https://github.com/hyprwm/aquamarine/pull/522
- Aquamarine v0.16.0 source `src/backend/drm/DRM.cpp`:
  https://github.com/hyprwm/aquamarine/blob/v0.16.0/src/backend/drm/DRM.cpp
- Aquamarine v0.16.0 release: https://github.com/hyprwm/aquamarine/releases/tag/v0.16.0
- Project GPU history: `docs/08-gpu.md` (old stack), `graphics/README.md`
- PanVK kbase patch set: https://github.com/Noysz/panvk-g99-jm
- Linux Panfrost: https://docs.kernel.org/gpu/panfrost.html ;
  https://docs.kernel.org/gpu/panthor.html
- Mesa PanVK: https://docs.mesa3d.org/drivers/panvk.html
- Reference project (unverified for T1101): https://github.com/snowopsdev/omarchy-iplay50-mini-pro

## 7b. Verified result (2026-12-23)

Hardware acceleration is **working and persistent** on the tested stack
(Hyprland 0.57.2-12.1, Aquamarine `omarchy/aquamarine 0.16.0-1.4`,
Mesa 26.3.1-3, native `panvk-fourfect`):

- Compositor: `GALLIUM_DRIVER=zink`, `GBM_ALWAYS_SOFTWARE=1`,
  `VK_DRIVER_FILES` → `panvk-fourfect` ICD,
  `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1`,
  `PANVK_KBASE_USER_CACHE_SYNC=0`, `LD_PRELOAD=drm-no-cursor.so`.
- Omarchy's Aquamarine 0.16.0-1.4 GBM EGL fallback creates a Zink/Mali-G57 MC2
  compositor renderer without any custom Aquamarine build. The old 0.15.1
  `aq-primary-zink.so` shim must NOT be preloaded.
- UWSM propagates compositor env to the user manager, so
  `/home/hypr/.config/default/hypr/autostart.lua` overrides Omarchy 4.6.1's
  autostart, clears GPU vars from the user manager, and wraps startup commands
  in `/opt/omarchy-tablet/gpu/app-env` (apps on llvmpipe). This avoids black
  Qt/GTK Wayland windows.
- Exact enable/rollback and rootfs installation: `freebufffindings.md`,
  commit `c0f2920`, and `rootfs/onboard/gpu-*.{env.example,sh}`.

## 8. Safety statement

No flashing, partition writes, bootloader/LK changes, HyperOS changes,
tablet package installs, or tablet file changes were made in this research
phase. The tablet was left running the software desktop.
