# Flashing T1101 Linux

For the complete preparation and install walkthrough (Morpheus, preflight,
builds, flash and rollback), start with [INSTALL.md](INSTALL.md).

Linux is written only while **Main** is the active ROM in Morpheus, using the
normal partition names. Never flash a prefixed (`m2_*`, `r2_*`) partition or any
`super` partition.

## Partition names

Morpheus gives the normal names to the active ROM:

| Active ROM | Main's partitions | ROM 2's partitions |
|---|---|---|
| Main | `boot_a`, `super`, `userdata`, ... | `r2_boot`, `r2_super`, `r2_userdata`, ... |
| ROM 2 | `m2_boot`, `m2_super`, `m2_userdata`, ... | `boot_a`, `super`, `userdata`, ... |

`m` = Main parked while another ROM runs; `r` = an inactive extra ROM. With
Main active, ROM 2 is `r2_*`.

## Files

From the GitHub Actions artifacts `omarchy-t1101-kernel` and
`omarchy-t1101-rootfs`, plus the ROM-2-active preflight backup:

| File | Artifact / source | Target |
|---|---|---|
| `boot-linux.img` | `omarchy-t1101-kernel` | `boot_a` (rebuilt GKI 5.10.237 with embedded stage0) |
| `omarchy-t1101-rootfs.sparse.img` | `omarchy-t1101-rootfs` | `userdata` (16 GiB ext4 Omarchy root, Android sparse) |
| `m2_boot.img` | ROM-2-active preflight (`../work/preflight-main/`) | rollback only (Main's original boot) |
| `SHA256SUMS` | each artifact directory | checksums |

`init_boot_b` (shared 8 MiB scratch) is optional; the install leaves it zeroed
and stage0 falls back to the built-in init.

Verify checksums in each artifact directory first:

```sh
(cd omarchy-t1101-kernel && sha256sum -c SHA256SUMS)
(cd omarchy-t1101-rootfs && sha256sum -c SHA256SUMS)
```

## Flash (Main active only)

Select **Main** in Morpheus and let it boot. Then:

```sh
adb reboot bootloader
fastboot devices
fastboot oem rom list            # must show "1: Main, active"
fastboot getvar current-slot     # expect: a
```

Only if Main is active:

```sh
fastboot flash userdata omarchy-t1101-rootfs.sparse.img
fastboot flash boot_a   boot-linux.img
fastboot reboot
```

Never flash any prefixed (`m2_*`, `r2_*`) partition, any `super`,
`vendor_boot`, `dtbo`, `vbmeta*`, `metadata`, `lk`, `preloader`, modem, TEE,
NVRAM/NVDATA, logo, persist, or misc partition.

## First boot and access

```sh
cd omarchy-t1101
tools/host-usbnet.sh --wait
tools/tablet          # root SSH over USB (prompts for password: admin)
```

Both `root` and desktop user `hypr` have password `admin` on fresh images.
Change both after first login (`passwd`, `sudo passwd root`).

## Rollback

With Main active in fastboot, using Main's `m2_boot.img` captured by the
ROM-2-active preflight (or the stock TECNO `boot.img`):

```sh
fastboot flash boot_a /path/to/m2_boot.img
```

Do not use a `boot_a.img` captured while ROM 2 was active; that is ROM 2's boot.

Restoring Android's `userdata` requires a factory reset from TECNO recovery with
Main active. Never wipe from ROM 2.

## Before any future flash

Run `boot/preflight-and-backup.sh` while **ROM 2 / HyperOS is active**
(Android booted into ROM 2, so Main is parked as `m2_*` and `m2_boot.img` is
Main's rollback image), review the live partition names and sizes, and keep a
copy of the output off-device. The script intentionally exits 3 with Main
active. When flashing, select Main in fastboot and re-confirm the live names
and sizes. Never restore Main from a `boot_a.img` taken while ROM 2 is active.
See [T1101-SAFETY.md](T1101-SAFETY.md).
