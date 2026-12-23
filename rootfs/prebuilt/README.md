# Prebuilt GPU payload

`omarchy-tablet-gpu.tar.gz` contains the **open-source** userspace GPU stack
that was built and verified natively on the T1101 tablet, so a freshly flashed
rootfs boots with full hardware acceleration without a 15-minute rebuild:

- `panvk-fourfect/`: Mesa PanVK kbase build (pinned Mesa `feeadb5f`, Noysz
  FourFect/G99 patches + `graphics/panvk/patches/fourfect-kbase-only-build.patch`
  + `panvk-kbase-signalled-export.patch`), used by Hyprland, Quickshell and
  general apps.
- `panvk-apps/`: same build installed under a separate prefix for Chrome's
  `--gpu-launcher`.
- `gl-finish.so`: compositor-only `glFlush -> glFinish` shim (built from
  `rootfs/onboard/gl-finish.c`), needed on this 5.10 `mediatek-drm` kernel.
- `zink-kopper-hw.so`: app-side shim (built from
  `graphics/shim/zink-kopper-hw.c`) so Qt/GTK Wayland windows use Zink's
  kopper Vulkan swapchain.
- `drm-no-cursor.so`: mandatory vendor cursor-ioctl guard.
- `compositor.env` + `enabled`: active GPU switches (delete both, or run
  `/opt/omarchy-tablet/gpu/gpu-off.sh`, to fall back to llvmpipe).
- Helper scripts (`app-env`, `gpu-app-env`, `gpu-off.sh`, `browser/*`).

No proprietary vendor modules, firmware, or Android partitions are included.
SHA-256 is verified by `rootfs/configure-rootfs.sh` before extraction.

Note: `.gitignore` ignores `*.tar.gz`; after replacing the tarball, stage it with
`git add -f rootfs/prebuilt/omarchy-tablet-gpu.tar.gz` and update
`EXPECTED_GPU_SHA` in `rootfs/configure-rootfs.sh`.
