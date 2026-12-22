# Omarchy on the TECNO MegaPad 11 (T1101)

**Target:** Arch Linux ARM with Omarchy 4.6.1 on Main, using the stock Android 12 GKI 5.10.237 kernel and vendor modules. ROM 2 / HyperOS is to remain untouched.

This repository adapts the boot architecture of [`snowopsdev/omarchy-iplay50-mini-pro`](https://github.com/snowopsdev/omarchy-iplay50-mini-pro). The MIT attribution is retained in `LICENSE` and `LICENSING.md`. IPlay-specific instructions and hardware files are not validated for this device; consult only the T1101 safety/build docs until the audit is complete.

## Safety status

- **First hardware boot (2026-12-22):** flashed to Main's `userdata` + `boot_a` with Main active. Kernel, stage0/stage1, USB link, systemd and the Omarchy desktop came up; rootfs grew to 92 GB; 84 vendor modules loaded with no failures. ROM 2 / HyperOS untouched.
- **Wi-Fi:** works (connected, internet OK). The first-boot panic came from WMT firmware not being found, then a second WMT init by `bt-up`. Fixed by exposing `/vendor/firmware` as `/lib/firmware/updates` and running Bluetooth only after a successful Wi-Fi init. Opt out with `/etc/omarchy-tablet/disable-connsys`.
- **Touch:** works once its firmware is reachable (same firmware fix). **Sound:** T1101 UCM in `rootfs/audio/`; speaker amps need their `aw87xxx_acf.bin` at boot — under test.
- Before any future write, run `boot/preflight-and-backup.sh` and retain its output off-device.
- **Morpheus naming (confirmed by its author):** the active ROM owns the normal names. With ROM 2 active, Main appears as `m2_*`; with Main active, ROM 2 appears as `r2_*`. Linux is flashed **only with Main active**, to Main's `boot_a`, Main's `userdata`, and shared `init_boot_b`.
- Never flash any prefixed partition (`m2_*`, `r2_*`), Main's `super`, Morpheus LK, `preloader`, or any other shared partition. Keep HyperOS and all other A/B partitions untouched.
- The stock `super.img` from the TECNO ROM archive was audited: its slot-0 LP metadata places `vendor_a` at `0xfb400000` and `vendor_dlkm_a` at `0x135700000`, matching the read-only mount offsets used by the port. Live preflight confirmed the same offsets in Main's `super`. Linux only reads `super` at runtime and never writes it.

See [`docs/T1101-SAFETY.md`](docs/T1101-SAFETY.md) before any device-side step, then [`docs/FLASHING.md`](docs/FLASHING.md) for the exact gated procedure. Do not flash based on archived/reference notes.

## Verified build baseline

- Device: TECNO MegaPad 11, T1101, MediaTek MT6789/MT8781.
- Kernel: Android common GKI 5.10.237, build `14119954`, common revision `f82f7360927ec011a4510c0e503d1aafd6d10df9`, clang `r416183b`.
- The rebuilt kernel passed the stock ABI comparison: 7,261 symbols identical; all 2,336 vendor-module oracle symbols matched.
- Kernel GitHub Actions run `50810578535` completed successfully. Its verified artifact (including `.config`) was downloaded locally to `../work/kernel-artifact-latest/`.
- The ALARM bootstrap archive has been downloaded and verified against SHA-256, MD5, and the pinned Arch Linux ARM signing-key fingerprint. Omarchy 4.6.1 packages and signing key were inspected; the rootfs workflow is under CI validation (see `docs/03-boot-and-rootfs.md`).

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
- `docs/` — build, safety, and the gated flashing procedure; older carryover docs require review.
- `tools/` — USB and SSH host utilities.

## Unvalidated carryover

The directories `audio/`, `gps/`, `graphics/`, `haptics/`, `perf/`, `power/`, `sensors/`, `shell-plugin/`, `touch-ui/`, `video/`, `omarchy/`, and `initramfs/rescue/` are quarantined for reference only; see [`quarantine/README.md`](quarantine/README.md). They are **not installed or read by the current T1101 build workflows** and are not validated for this device. The old detailed docs 06–13 are prominently marked unverified; do not install those files or infer hardware support from their prior-device test results.
