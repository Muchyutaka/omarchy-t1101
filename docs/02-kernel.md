# T1101 Android GKI kernel build

The port rebuilds the T1101's own Android 12 GKI kernel rather than using mainline Linux. The stock vendor modules and firmware remain on their Android partitions and must not be copied into the public repository.

## Pinned baseline

- Kernel: `5.10.237-android12-9-00014-gf82f7360927e-ab14119954`
- Google CI build: `14119954`
- Common revision: `f82f7360927ec011a4510c0e503d1aafd6d10df9`
- Branch: `common-android12-5.10-2025-06`
- Toolchain: Android clang `r416183b` / clang 12.0.5
- Stock kernel `Image` was verified byte-identical to Google's CI artifact.

## CI result

Kernel GitHub Actions run `50753853781` completed successfully. The ABI comparison reported 7,261 stock symbols identical with no changes or missing symbols; the vendor module CRC oracle reported 2,336 symbols with no mismatches. The build keeps stock KASAN, full LTO, CFI, and MODVERSIONS, and disables only debug information to fit runner memory.

The local downloaded artifact is `../work/kernel-artifact-latest/` and now includes the named kernel `config`. Verify its `SHA256SUMS` before using it. It is not hardware-validated and must not be flashed before the T1101 live backup/preflight gate.

## Boot/initramfs notes

The kernel image embeds stage0 `/linuxinit` and `rdinit=/linuxinit`. Stage0 loads stock vendor ramdisk modules, then looks for a raw, uncompressed newc cpio stage1 in shared `init_boot_b`, falling back to the built-in init if stage1 is absent. The produced stage1 artifact must remain below 8 MiB.

Dispatch `.github/workflows/kernel.yml` to reproduce the build. Do not copy proprietary vendor modules or firmware into the repository or artifact.
