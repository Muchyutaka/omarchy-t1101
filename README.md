# Omarchy on the TECNO MegaPad 11 (T1101)

![Omarchy on the TECNO MegaPad 11 T1101](docs/images/t1101-hero.jpg)

Arch Linux ARM with Omarchy 4.6.2 on the TECNO MegaPad 11 (T1101, MT6789/MT8781).
It installs to Main's `userdata` and `boot_a` under Morpheus multiboot and leaves
ROM 2 / HyperOS untouched. The kernel is the stock Android 12 GKI 5.10.237 rebuilt
with an ABI-compatible config; the original vendor modules and firmware stay on
Main's read-only partitions.

New here? [docs/INSTALL.md](docs/INSTALL.md) covers Morpheus setup, backups,
building locally or with GitHub Actions, flashing, first boot and rollback.
Hardware notes are in [docs/WORKING-STATE.md](docs/WORKING-STATE.md).

## Status

Hyprland runs on GPU acceleration at 1920x1200 / 60 Hz with touch,
auto-rotation (Super+R flips it), brightness control, Squeekboard (Super+K),
Wi-Fi, Bluetooth audio, USB debug/host switching (Super+O), hall cover
detection, three-finger workspace swipes, and battery/charging status through
a patched `upowerd`. Root SSH works over USB and Wi-Fi, the lock screen works,
and the rootfs grows to fill `userdata` on first boot.

Known issues:

- Only the right internal speaker works.
- Suspend/resume and camera are untested.
- Battery percentage is an estimate; the kernel GM3.0 gauge has no NVRAM calibration.
- 90 Hz causes a DSI reset loop, so the panel stays at 60 Hz.
- No on-screen boot logs; enabling the framebuffer console changes vendor module CRCs.
- Chromium uses software video decode.

## Flashing and access

Read [docs/T1101-SAFETY.md](docs/T1101-SAFETY.md) and
[docs/FLASHING.md](docs/FLASHING.md) before writing anything. Only Main is
written, with Main active in Morpheus: `userdata` and `boot_a`. Never flash
`m2_*` / `r2_*`, `super`, `vendor_boot`, `dtbo`, `vbmeta*`, LK, preloader, or
other shared partitions. Run `boot/preflight-and-backup.sh` while ROM 2 is
active before flashing.

Fresh images autologin as `hypr` with password `admin`; `root` SSH also uses
`admin`. Run `passwd` and `sudo passwd root` after first boot. `alarm` is
locked. In initramfs rescue mode, passwordless root telnet is available on
`172.16.42.1:23` over USB; only use it on a trusted host.

## Building

GitHub Actions builds the kernel (`.github/workflows/kernel.yml`), rootfs
(`.github/workflows/rootfs.yml`) and an optional helper binary
(`.github/workflows/helpers.yml`). Run them manually from the Actions tab on a
fork. Local build steps are in [docs/INSTALL.md](docs/INSTALL.md); workflow
details are in [docs/BUILD.md](docs/BUILD.md).

The source is split into `kernel/`, `initramfs/`, `boot/`, `rootfs/`,
`connectivity/`, `power/`, `graphics/`, `omarchy/`, `sensors/`, `tools/` and
`docs/`; old iPlay-era files are in `archive/`. The boot architecture started
from [`snowopsdev/omarchy-iplay50-mini-pro`](https://github.com/snowopsdev/omarchy-iplay50-mini-pro);
see `LICENSE` and `LICENSING.md` for attribution.
