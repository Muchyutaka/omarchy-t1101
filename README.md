# Omarchy on the TECNO MegaPad 11 (T1101)

![Omarchy on the TECNO MegaPad 11 T1101](docs/images/omarchy-tablet-hero.png)

Arch Linux ARM with Omarchy for the **TECNO MegaPad 11** (T1101, MT6789/MT8781).

- Installs to Main's `userdata` and `boot_a` under Morpheus multiboot, leaving ROM 2 untouched.
- Runs the stock Android 12 GKI 5.10.237 kernel, rebuilt with an ABI-compatible config.
- Uses the original vendor modules and firmware from Main's read-only partitions.

**New here?** Start with the [installation guide](docs/INSTALL.md). It covers Morpheus setup, backups, building (locally or with GitHub Actions), flashing, first boot and rollback.

> **Handoff context:** see [HANDOFF-T1101-MASTER.md](HANDOFF-T1101-MASTER.md) for the current vendor-kernel Omarchy branch, build/recovery entry points, stock-ROM hash and safety rules. The separate Linux 7.3.3 mainline port is documented only on the `mainline` branch.

## Contents

- [What works](#what-works)
- [Known issues](#known-issues)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [Flashing safely](#flashing-safely)
- [First boot and access](#first-boot-and-access)
- [Building](#building)
- [Repository layout](#repository-layout)
- [Credits and license](#credits-and-license)

## What works

| Area | Details |
| --- | --- |
| Display | GPU-accelerated Hyprland at 1920x1200, 90 Hz (60/90 Hz toggle supported) |
| Input | Touch, three-finger workspace swipes, Squeekboard on-screen keyboard |
| Screen control | Auto-rotation, brightness, lock screen, hall cover detection |
| Connectivity | Wi-Fi, Bluetooth audio, USB debug/host switching |
| Audio | Built-in stereo speakers and microphone through PipeWire |
| Power | Battery and charging status through a patched `upowerd` |
| Video | Arch Chromium plays YouTube with H.264 software decode; the MediaTek VCU runtime is installed but browser access stays locked (see known issues) |
| Access | Root SSH over USB and Wi-Fi |
| Storage | Root filesystem grows to fill `userdata` on first boot |

For hardware notes, see [WORKING-STATE.md](docs/WORKING-STATE.md).

## Known issues

| Area | Issue |
| --- | --- |
| Power | Suspend/resume is untested. |
| Battery | The percentage still comes from the kernel GM3.0 gauge, which has no NVRAM current calibration. UPower now prefers the live coulomb SOC over a stale UI SOC, but this is not a factory-calibrated fuel gauge. |
| Boot logs | Nothing is shown on screen. Enabling the framebuffer console changes vendor module CRCs. |
| Video | Chromium uses software H.264 decode; VCU browser access is locked because the hardware path caused decode ACK timeouts and playback stalls. YouTube stops around 0:45 if the system timezone is UTC (PO-token attestation); the timezone is auto-detected from the network on connection. |
| Camera | Untested. |

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| <kbd>Super</kbd> + <kbd>K</kbd> | Enable/disable on-screen keyboard (Squeekboard) |
| <kbd>Super</kbd> + <kbd>R</kbd> | Flip screen rotation |
| <kbd>Super</kbd> + <kbd>O</kbd> | Switch USB between debug and host mode |

## Flashing safely

> [!CAUTION]
> Read [T1101-SAFETY.md](docs/T1101-SAFETY.md) and [FLASHING.md](docs/FLASHING.md) **before writing anything** to the device.

1. With **ROM 2** active, run `boot/preflight-and-backup.sh` before flashing.
2. Flash with **Main** active in Morpheus.
3. Write **only** Main's `userdata` and `boot_a`.

**Never flash** any of the following:

- `m2_*` or `r2_*`
- `super`, `vendor_boot`, `dtbo` or `vbmeta*`
- LK or preloader
- Any other shared partition

## First boot and access

Fresh images log in automatically as `hypr`.

| Account | Default password |
| --- | --- |
| `hypr` | `admin` |
| `root` (including SSH) | `admin` |
| `alarm` | Locked |

> [!IMPORTANT]
> Change both default passwords right after first boot. Root SSH works over Wi-Fi, so do this before joining a network you don't trust.
>
> ```sh
> passwd
> sudo passwd root
> ```

**Rescue mode:** the initramfs offers passwordless root telnet over USB at `172.16.42.1:23`. Only use it with a trusted host.

## Building

GitHub Actions can build each component. Fork the repository, then run the workflows manually from the **Actions** tab.

| Component | Workflow |
| --- | --- |
| Kernel | `.github/workflows/kernel.yml` |
| Root filesystem | `.github/workflows/rootfs.yml` |
| Helper binary (optional) | `.github/workflows/helpers.yml` |

- **Local builds:** see [INSTALL.md](docs/INSTALL.md).
- **Workflow details:** see [BUILD.md](docs/BUILD.md).

## Repository layout

| Purpose | Directories |
| --- | --- |
| Boot and kernel | `kernel/`, `initramfs/`, `boot/` |
| System and desktop | `rootfs/`, `omarchy/` |
| Hardware support | `connectivity/`, `power/`, `graphics/`, `sensors/` |
| Tools and documentation | `tools/`, `docs/` |
| Old iPlay-era files | `archive/` |

## Credits and license

The boot architecture started from [`snowopsdev/omarchy-iplay50-mini-pro`](https://github.com/snowopsdev/omarchy-iplay50-mini-pro). See [LICENSE](LICENSE) and [LICENSING.md](LICENSING.md) for attribution.
