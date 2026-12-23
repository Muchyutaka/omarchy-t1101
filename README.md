# Omarchy on the TECNO MegaPad 11 (T1101)

![Omarchy 4.6.1 desktop on the TECNO MegaPad 11](docs/images/t1101-desktop.jpg)

This is a port of Arch Linux ARM and Omarchy 4.6.1 to the TECNO MegaPad 11
(T1101, MediaTek MT8781/MT6789). Linux runs from Main's `userdata` and `boot_a`
under Morpheus multiboot. The boot chain is the stock Android 12 GKI 5.10.237
kernel, rebuilt with an ABI-compatible configuration, plus the original vendor
modules and firmware from Main's read-only partitions. ROM 2 / HyperOS is left
untouched.

The boot architecture is based on
[`snowopsdev/omarchy-iplay50-mini-pro`](https://github.com/snowopsdev/omarchy-iplay50-mini-pro).
Attribution is kept in `LICENSE` and `LICENSING.md`; iPlay-specific hardware
files and older notes are carryover and are not used for this device.

## Current state

The tablet boots to a working Hyprland desktop with hardware acceleration.
See [docs/WORKING-STATE.md](docs/WORKING-STATE.md) for the full hardware
checklist and open items.

Working:

- Display, touch, and auto-rotation (Super+R flips the output manually).
- On-screen keyboard (squeekboard auto-shows on text fields; Super+K toggles it).
- Wi-Fi and Bluetooth audio.
- Hardware acceleration through Zink + PanVK on the Mali-G57 MC2; Hyprland
  compositing, blur, animations, and Chromium rendering run on the GPU.
- USB host / OTG auto-switch (Super+O), USB mouse, and the USB debug link.
- Hall smart cover (screen off/on) and three-finger workspace swipes.
- Battery percentage, charging state, and power panel, using a patched
  `upowerd` and udev rules (8 Ah / 30.8 Wh battery).
- Root SSH over the USB gadget and Wi-Fi, lock screen PAM, and first-boot
  ext4 growth to fill `userdata`.

Not finished or currently limited:

- Only the right internal speaker works. The left channel is not enabled in
  the current audio route.
- Suspend/resume and the camera are untested.
- Battery percentage comes from the kernel GM3.0 gauge running without NVRAM
  calibration, so it is an estimate.
- The panel runs at 60 Hz. 90 Hz causes a DSI reset/blank loop.
- On-screen boot logs are not available; enabling the framebuffer console
  changed vendor module symbol CRCs.
- Chromium uses software video decode.

## Flashing safety

The install touches Main only, with Main active in Morpheus:

- `userdata` holds the Omarchy root filesystem.
- `boot_a` holds the rebuilt kernel image.
- `init_boot_b` is left zeroed.
- ROM 2, all `m2_*` / `r2_*` partitions, `super`, `vendor_boot`, `dtbo`,
  `vbmeta`, LK, preloader, and other shared partitions stay untouched.

Before any future flash, run `boot/preflight-and-backup.sh`, read
[docs/T1101-SAFETY.md](docs/T1101-SAFETY.md), and follow
[docs/FLASHING.md](docs/FLASHING.md). Never flash a prefixed partition
(`m2_*`, `r2_*`) or any `super` partition.

## Builds

Builds run in GitHub Actions rather than on the tablet:

- `.github/workflows/kernel.yml` rebuilds GKI 5.10.237 and verifies the stock
  symbol ABI and vendor module CRCs.
- `.github/workflows/rootfs.yml` builds the Arch Linux ARM + Omarchy 4.6.1
  aarch64 rootfs, static MediaTek connectivity helpers, `fgd-kernel-mode`, and
  the prebuilt GPU payload.
- `.github/workflows/helpers.yml` builds the standalone helper binaries.

The kernel workflow checks 7,261 stock symbols and 2,336 vendor-module oracle
symbols. See [docs/BUILD.md](docs/BUILD.md) for the build and artifact
verification steps.

## Repository layout

- `kernel/` — pinned GKI rebuild and ABI/CRC verification.
- `initramfs/` — stage0 and stage1 boot and rescue chain.
- `boot/` — boot image tools and read-only preflight/backup script.
- `rootfs/` — ALARM/Omarchy image build, T1101 bring-up, and fixes baked into
  future images.
- `connectivity/` — MediaTek Wi-Fi/Bluetooth helpers.
- `power/` — `fgd-kernel-mode` and power tools.
- `graphics/` — PanVK source/build scripts and GPU shims.
- `omarchy/` — staged Omarchy settings (monitors, autostart, shell configs).
- `sensors/` — T1101 sensor udev rules and rotation helper.
- `tools/` — tablet SSH/USB host utilities.
- `docs/` — bring-up notes, build/flashing instructions, and safety rules.
- `quarantine/` — carryover from iPlay port (reference material, not installed).

Carryover from the iPlay port is kept under `audio/`, `gps/`, `haptics/`,
`perf/`, `shell-plugin/`, `touch-ui/`, `video/`, and `quarantine/`, with
matching historical notes in `docs/06`–`docs/13` marked unverified. These are
reference material and are not installed by the T1101 build.
