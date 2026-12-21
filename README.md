# Omarchy on the TECNO MegaPad 11 (T1101)

**Target:** Arch Linux ARM with Omarchy 4.6.1 on Main, using the stock Android 12 GKI 5.10.237 kernel and vendor modules. ROM 2 / HyperOS is to remain untouched.

This repository adapts the boot architecture of [`snowopsdev/omarchy-iplay50-mini-pro`](https://github.com/snowopsdev/omarchy-iplay50-mini-pro). The MIT attribution is retained in `LICENSE` and `LICENSING.md`. IPlay-specific instructions and hardware files are not validated for this device; consult only the T1101 safety/build docs until the audit is complete.

## Safety status

- **No device flashing or hardware validation has occurred in this work session.** No tablet is connected.
- Before any future write, run `boot/preflight-and-backup.sh` and retain its output off-device.
- From ROM2/fastboot, the planned targets are `m2_boot`, `m2_userdata`, and shared `init_boot_b` only, after checking live partition names, sizes, slots, and hashes.
- Never write `m2_super`, `m2_vendor_boot`, `m2_dtbo`, `m2_metadata`, `m2_vbmeta*`, Morpheus LK, `preloader`, or any other shared partition. Keep HyperOS and all other A/B partitions untouched.
- The current `m2_super` metadata evidence is unresolved. The new port does not write or depend on `m2_super` while booting from ROM2.

See [`docs/T1101-SAFETY.md`](docs/T1101-SAFETY.md) before any device-side step. Do not flash based on archived/reference notes.

## Verified build baseline

- Device: TECNO MegaPad 11, T1101, MediaTek MT6789/MT8781.
- Kernel: Android common GKI 5.10.237, build `14119954`, common revision `f82f7360927ec011a4510c0e503d1aafd6d10df9`, clang `r416183b`.
- The rebuilt kernel passed the stock ABI comparison: 7,261 symbols identical; all 2,336 vendor-module oracle symbols matched.
- Kernel GitHub Actions run `50753853781` completed successfully. Its verified artifact (including `.config`) was downloaded locally to `../work/kernel-artifact-latest/`.
- The ALARM bootstrap archive has been downloaded and verified against SHA-256, MD5, and the pinned Arch Linux ARM signing-key fingerprint. Omarchy 4.6.1 packages/signing key were inspected; the rootfs workflow is being validated.

## Builds and outputs

Builds must run in GitHub Actions; do not build the kernel, root filesystem, or connectivity binaries on the tablet.

- `.github/workflows/kernel.yml` builds the GKI kernel, boot image, and initramfs artifacts.
- `.github/workflows/rootfs.yml` builds static MediaTek connectivity helpers and the Omarchy 4.6.1 aarch64 root filesystem.
- Rootfs image generation disables ext4 `orphan_file` and `metadata_csum_seed`, which are not supported by this 5.10 kernel.
- Proprietary vendor modules, firmware, and `super.img` are not published or bundled.

The workflows are under validation. No rootfs or final transfer artifact should be treated as ready until the Actions run succeeds and its checksums and image metadata are reviewed.

## Repository map

- `kernel/` — pinned GKI rebuild and ABI verification.
- `initramfs/` — embedded stage0 and stage1 boot/rescue chain.
- `boot/` — Android boot-image tools and read-only preflight/backup script.
- `rootfs/` — ALARM extraction, Omarchy installation, image creation, and T1101 vendor-module bring-up.
- `connectivity/` — authenticated static helper build and MediaTek Wi-Fi/Bluetooth scripts.
- `docs/` — build and T1101 safety status; older carryover docs require review.
- `tools/` — USB and SSH host utilities.

## Unvalidated carryover

The directories `audio/`, `gps/`, `graphics/`, `haptics/`, `perf/`, `power/`, `sensors/`, `shell-plugin/`, `touch-ui/`, `video/`, and `omarchy/` contain experiments or user-interface work carried over from the iPlay project. They are **not installed by the current T1101 rootfs workflow** and are not validated for this device. The old detailed docs 06–13 are prominently marked unverified; do not install those files or infer hardware support from their prior-device test results.
