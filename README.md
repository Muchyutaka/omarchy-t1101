<h1 align="center">Omarchy on the TECNO MegaPad 11 (T1101)</h1>

<p align="center"><b>Arch Linux ARM + Omarchy with the stock Android 12 GKI 5.10.237 vendor stack</b></p>

This repository ports the Omarchy-on-Android-tablet boot architecture to the TECNO MegaPad 11 (T1101, MT6789/MT8781). It is adapted from [`snowopsdev/omarchy-iplay50-mini-pro`](https://github.com/snowopsdev/omarchy-iplay50-mini-pro), MIT licensed and preserved under `LICENSE` / `LICENSING.md`.

## Safety model

- The Linux installation targets **Main** under Morpheus by using `m2_boot`, `m2_userdata`, and shared `init_boot_b`.
- It does **not** modify `m2_super`, `m2_vendor_boot`, `m2_dtbo`, `m2_metadata`, or Morpheus/vbmeta partitions.
- ROM 2 / HyperOS is left untouched.
- No flashing scripts are run against a device by this repository build stage.
- Live partition backups and preflight checks are mandatory before any later flash step.

## Kernel baseline

- Android 12 GKI 5.10.237
- Google build `14119954`
- common commit `f82f7360927ec011a4510c0e503d1aafd6d10df9`
- branch `common-android12-5.10-2025-06`
- clang r416183b / clang 12.0.5
- `.scmversion=-android12-9-00014-gf82f7360927e`
- `BUILD_NUMBER=14119954`
- stock banner timestamp: `Wed Sep 17 09:13:52 UTC 2025`
- stock `Image` is verified byte-identical to Google's CI artifact for build 14119954

## Build outputs

GitHub Actions builds:

- embedded-stage0 kernel `boot.img` for T1101
- raw stage1 cpio for `init_boot_b` / shared `init_boot_b`
- stock rollback `boot.img`
- ABI / CRC verification reports
- SHA-256 manifests

## Repository layout

- `kernel/` - pinned GKI rebuild and ABI verification
- `initramfs/` - stage0/stage1 rescue chain
- `boot/` - Android boot-image and read-only preflight/backup tools
- `rootfs/` - ALARM and Omarchy root filesystem
- `docs/` - T1101 adaptation notes
- `tools/` - desktop USB/SSH helpers

## Status

Repository and workflow setup is in progress. Device flashing is blocked until the T1101 is connected and live `m2_*` preflight, backups, and Morpheus slot state are verified.
