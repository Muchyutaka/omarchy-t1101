# Build status

The target build is Google GKI 5.10.237, build 14119954. The stock T1101 `Image` is byte-identical to the CI artifact.

Build in GitHub Actions. Do not copy proprietary vendor modules or vendor firmware into this repository.

## CI

Run `.github/workflows/kernel.yml` from GitHub Actions or dispatch it manually. It builds:

- `boot-linux.img`
- `boot-stock-restore.img`
- `stage1.cpio`
- `stage1-rescue.cpio`
- `stage1-diag.cpio`
- kernel ABI / SHA-256 artifacts

## Local

The local kernel scripts require git, curl, clang r416183b, make, bc, flex, bison, lz4, cpio, and qemu-aarch64 for initramfs applet enumeration. The reference initramfs builder also requires qemu-aarch64 to run BusyBox `--list`; GitHub Actions should provide it or a CI-specific busybox applet manifest.
