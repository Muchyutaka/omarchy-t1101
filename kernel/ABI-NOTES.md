# T1101 kernel build notes

Base: Google GKI `android12-5.10-2025-06`, revision `f82f7360927ec011a4510c0e503d1aafd6d10df9`,
build `14119954`, clang `r416183b`. The stock `Image` is byte-identical to CI build `14119954`.

## Intentional config changes vs stock (`kernel/stock.config`)

ABI-relevant/device features (verified against stock `vmlinux.symvers` by `abicmp.py` and
against the vendor module oracle by `check-oracle.py`):

- `CONFIG_DEVTMPFS=y`, `CONFIG_DEVTMPFS_MOUNT=y`
- `CONFIG_FHANDLE=y`
- `CONFIG_AUTOFS_FS=y`
- `CONFIG_VT=y`
- `CONFIG_PID_NS=y`, `CONFIG_USER_NS=y`
- `CONFIG_INITRAMFS_SOURCE="<initramfs-builtin.cpio>"`
- `CONFIG_CMDLINE="<stock> rdinit=/linuxinit"`
- `CONFIG_UNUSED_KSYMS_WHITELIST="<abi_symbollist.raw>"`
- `CONFIG_INITRAMFS_COMPRESSION_GZIP=y`

Build-resource reductions (not part of the KMI; chosen because the stock KASAN+DEBUG_INFO+
Full-LTO build exceeded the 16 GB GitHub-hosted runner and was SIGTERMed):

- `# CONFIG_KASAN is not set` (removes the KASAN-only `kasan_flag_enabled` export; listed in
  `kernel/abi-exceptions.txt`, not imported by any stock vendor module)
- `# CONFIG_DEBUG_INFO is not set`

The exact generated diff is emitted as `config-vs-stock.diff` in the CI artifact. Do not
re-enable the build-resource options without checking the runner memory budget.
