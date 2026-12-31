# T1101 master-branch handoff — read this first

This file documents the **`master`** branch only: the existing Omarchy Linux
installation on the TECNO MegaPad 11 (T1101, MT6789/MT8781) using the rebuilt
vendor GKI kernel. The separate Linux 7.3.3 mainline port lives on the
`mainline` branch; see `HANDOFF-T1101-MAINLINE.md` on that branch. Do not mix
the two.

## Branch purpose

- `master`: vendor-kernel Omarchy Linux. Kernel is the stock Android 12 GKI
  5.10.237, rebuilt ABI-compatibly; userspace is Arch Linux ARM + Omarchy.
  It uses stock vendor modules/firmware from the Android partitions.
- `mainline`: separate mainline Linux 7.3.3 port. It does not boot on the
  tablet yet as of 2026-12-31. This branch is not involved in that port.
- Repo: `Muchyutaka/omarchy-t1101` (`origin`).

## Where the authoritative master documentation is

Read these in order:

1. [`README.md`](README.md) — project overview, install, build, safety.
2. [`docs/IMPLEMENTATION.md`](docs/IMPLEMENTATION.md) — implementation-level
   architecture: boot chain, kernel/initramfs/rootfs internals, file map, CI.
3. [`docs/INSTALL.md`](docs/INSTALL.md) — full install/build/flash/first-boot
   flow, including Morpheus multiboot and rollback.
4. [`docs/WORKING-STATE.md`](docs/WORKING-STATE.md) — what works/does not work
   on the current Omarchy installation.
5. [`docs/FLASHING.md`](docs/FLASHING.md) — exact partition/flash procedure and
   warnings.
6. [`docs/T1101-SAFETY.md`](docs/T1101-SAFETY.md) — write scope, rescue mode,
   recovery rules.
7. [`docs/02-kernel.md`](docs/02-kernel.md) — stock GKI kernel/stage0 details.
8. [`docs/03-boot-and-rootfs.md`](docs/03-boot-and-rootfs.md) — boot chain and
   rootfs layout.

## Master build/recovery entry points

- `kernel/build.sh` — rebuild the stock GKI 5.10.237 kernel (`Image.gz`,
  ABI/config checks).
- `initramfs/build-initramfs.py` and `initramfs/initramfs-src/` — stage0 /
  built-in initramfs.
- `boot/mkboot.sh linux` — build Android boot v4 `boot-linux.img` from
  `work/kernel/dist/Image.gz` (no flashing).
- `boot/preflight-and-backup.sh` — capture live partition state before writes.
- `boot/fetch-mkbootimg.sh` — fetch the pinned AOSP mkbootimg.
- `kernel/` config and `kernel/oracle/` documented vendor module/ABI data.
- `rootfs/`, `power/`, `connectivity/`, `initramfs/` — userspace and helpers.

## Current master status (summary of existing docs)

- Installs to Main's `userdata` (ext4 Omarchy root) and `boot_a` under Morpheus
  multiboot; ROM 2 is preserved.
- Runs the rebuilt stock Android 12 GKI 5.10.237 kernel, ABI-compatible with
  vendor modules; rootfs is Arch Linux ARM + Omarchy.
- Display, touch, audio, USB debug link, Wi-Fi/BT, charger/gauge are documented
  in `docs/WORKING-STATE.md` with known limitations.
- Default rootfs access is over the USB gadget at tablet `172.16.42.1`, host
  `172.16.42.2`; credentials and first-boot password changes are in
  `docs/INSTALL.md`. Do not copy credentials into new documentation.
- Rescue telnet (initramfs, passwordless root) is documented in
  `docs/T1101-SAFETY.md`; use only on a trusted host.

## Flashing safety

- Never flash while working on the `mainline` branch. This handoff does not
  grant permission to write any partition.
- Master write scope (when explicitly approved): Main's `userdata` and
  `boot_a`; shared `init_boot_b` as documented. Never write `super`,
  `vendor_boot*`, `dtbo*`, `metadata`, `vbmeta*`, `lk`, preloader, modem, TEE,
  NVRAM/NVDATA, logo, persist, misc, or `m2_*`/`r2_*`.
- Confirm Main is active, slot `a`, and verify live partition sizes against
  the preflight before any write.
- The old local `work/` preflight/backups were deleted during a disk cleanup.
  The stock ROM zip is the retained source; see below.

## Stock ROM retained for recovery

```text
Tecno-MegaPad-11-T1101-27.zip
size 6.3 GiB
sha256 b6036b918296e308d842110c3aaf0df414cd628b172084079c66826209852c2b
```

It contains `boot.img` (Android boot v4, 67,108,864 bytes; kernel 19,659,735
bytes; ramdisk 1,380,093 bytes; SHA-256
`cd5014801188c3cf846fa643b8939abdb82053920d9c9fa05caa0fb25c0267ef`).
This is a stock Android/TECNO boot image, **not** the current vendor Omarchy
Linux `boot_a` image. Verify recovery compatibility before flashing it.

## Local checkout being deleted

The local `~/t1101linux` tree was cleaned to free storage. Repo state is on
GitHub; this document and all existing `docs/` are on `master`. The mainline
port state is on `mainline` in `HANDOFF-T1101-MAINLINE.md`. Keep the stock ROM
zip; do not commit it to the repository.
