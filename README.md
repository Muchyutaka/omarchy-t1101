# Omarchy on the TECNO MegaPad 11 (T1101)

Arch Linux ARM + Omarchy 4.6.1 on the TECNO MegaPad 11 (T1101, MediaTek
MT6789/MT8781), installed to Main's `userdata` and `boot_a` under Morpheus
multiboot. It runs the stock Android 12 GKI 5.10.237 kernel rebuilt with an
ABI-compatible config plus the original vendor modules and firmware from Main's
read-only partitions. ROM 2 / HyperOS is untouched.

**New to this port? Follow [docs/INSTALL.md](docs/INSTALL.md)** for Morpheus
setup, backup/preflight, building locally or with GitHub Actions, flashing,
first boot and rollback.

![Omarchy desktop on the T1101](docs/images/t1101-desktop.jpg)

![foot with fastfetch on the T1101](docs/images/t1101-fastfetch.jpg)

## Status

The tablet boots to a working Hyprland desktop on GPU acceleration. Full
hardware notes are in [docs/WORKING-STATE.md](docs/WORKING-STATE.md).

Working:

- Display at 1920x1200 / 60 Hz, touch, auto-rotation (Super+R flips
  manually), and a brightness slider in the Display panel.
- Squeekboard on-screen keyboard (auto-shows on text fields, Super+K toggles).
- Wi-Fi, Bluetooth audio, and the USB debug link.
- Zink + PanVK on the Mali-G57 MC2 for Hyprland compositing, blur, animations,
  and Chromium rendering.
- USB host / OTG auto-switch (Super+O) and USB mouse.
- Hall smart cover (screen off/on) and three-finger workspace swipes.
- Battery percentage, charging state, and power panel with a patched `upowerd`
  (8 Ah / 30.8 Wh battery).
- Root SSH over USB and Wi-Fi, lock screen, and first-boot ext4 growth to fill
  `userdata`.

Known limits:

- Only the right internal speaker works.
- Suspend/resume and camera are untested.
- Battery percentage uses the kernel GM3.0 gauge without NVRAM calibration, so
  it is an estimate.
- 90 Hz causes a DSI reset loop; the panel stays at 60 Hz.
- No on-screen boot logs; enabling the framebuffer console changed vendor module
  symbol CRCs.
- Chromium uses software video decode.

In initramfs rescue mode the USB debug link also runs a passwordless root
telnet on `172.16.42.1:23` (`continue-boot` retries boot; telnet stops once
Linux starts). Only connect the USB cable to a host you trust while in rescue.

## Flashing

Only Main is touched, with Main active in Morpheus:

- `userdata` — Omarchy root filesystem.
- `boot_a` — rebuilt kernel image.
- `init_boot_b` — left zeroed.

ROM 2, all `m2_*` / `r2_*` partitions, `super`, `vendor_boot`, `dtbo`,
`vbmeta`, LK, preloader, and other shared partitions are never written.

Before flashing anything, run `boot/preflight-and-backup.sh` and read
[docs/T1101-SAFETY.md](docs/T1101-SAFETY.md) and
[docs/FLASHING.md](docs/FLASHING.md). Never flash a prefixed partition
(`m2_*`, `r2_*`) or any `super` partition.

## First boot and accounts

Fresh images autologin as desktop user `hypr` with the default password `admin`;
`root` also uses password `admin` for SSH, and idle lock/screensaver are
disabled. Run `passwd` as `hypr` and `sudo passwd root` after first boot to
replace `admin` before exposing the tablet to other networks. `alarm` is locked;
use `tools/tablet` for password SSH to root, or `sudo -i` from `hypr`.

## Builds

Builds run in GitHub Actions:

- `.github/workflows/kernel.yml` — rebuilds GKI 5.10.237 and checks the stock
  symbol ABI and vendor module CRCs (7,261 stock symbols and 2,336 oracle
  symbols).
- `.github/workflows/rootfs.yml` — builds the ALARM + Omarchy rootfs,
  connectivity helpers, `fgd-kernel-mode`, and the prebuilt GPU payload.
- `.github/workflows/helpers.yml` — standalone helper binaries.

See [docs/BUILD.md](docs/BUILD.md) for details and
[docs/INSTALL.md](docs/INSTALL.md) for the complete install walkthrough.

## Layout

- `kernel/` — pinned GKI rebuild and ABI/CRC verification.
- `initramfs/` — stage0 and stage1 boot and rescue chain.
- `boot/` — boot image tools and read-only preflight/backup script.
- `rootfs/` — rootfs image build, T1101 bring-up, and baked-in fixes.
- `connectivity/` — MediaTek Wi-Fi/Bluetooth helpers.
- `power/` — `fgd-kernel-mode` and power tools.
- `graphics/` — PanVK build scripts and GPU shims.
- `omarchy/` — staged Omarchy settings (monitors, autostart, shell configs).
- `sensors/` — sensor udev rules and rotation helper.
- `tools/` — tablet SSH/USB host utilities.
- `docs/` — bring-up notes, build/flashing instructions, and safety rules.

Old iPlay-era files and notes are under `archive/` and are not used by the
T1101 build.

The boot architecture started from
[`snowopsdev/omarchy-iplay50-mini-pro`](https://github.com/snowopsdev/omarchy-iplay50-mini-pro).
Attribution is in `LICENSE` and `LICENSING.md`.
