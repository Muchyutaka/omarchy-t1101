# Mainline kernel build implementation

Entry point: `mainline/scripts/build-t1101.sh [dtbs|image|boot]`.
CI: `.github/workflows/mainline.yml` (push to `mainline` or manual dispatch).

## Inputs

- Linux 7.3.3 tarball (`cdn.kernel.org`), extracted to `work/mainline/`.
- Q25 MT6789 patch directory:
  `mainline/reference/q25/patches/mt6789-soc/`.
- Q25 kernel config:
  `mainline/reference/q25/config/config-mt6789-mainline-7.3.aarch64`.
- Board DTS/SoC DTSI: `mainline/dts/`.
- Local patches: `mainline/patches/0001...`, `0002...` (debug markers).
- Alpine static busybox APK, pinned SHA-256 in the script.
- Pinned AOSP mkbootimg fetched by `boot/fetch-mkbootimg.sh`.

## Patch order

1. Q25 `0001`..`0023`.
2. Generic fixes `0025 0026 0027 0029 0030 0031 0033 0034 0035`; `0024`,
   `0028`, `0032` are Q25-board-only. `0025/0029/0031` need `0024` context and
   are skipped by the script.
3. `0001-arm64-embed-mt6789-t1101-dtb-in-head.S.patch`.
4. `0002-t1101-fb-boot-markers.patch` (temporary debug; remove for production).

`.t1101-prepared` prevents re-applying patches in an extracted tree.

## Stages

`prepare_tree` → download/extract/patch; `sync_board` → copy DTS/DTSI, add DTB
target; `prepare_config` → config/olddefconfig, `LOCALVERSION=-t1101`,
initramfs source, required built-ins; `prepare_initramfs` → busybox + applet
symlinks + mount dirs; `build_dtb`; `build_image` (force `head.o`/`vmlinux`
rebuild because the DTB is `.incbin`-ed); `build_boot` (Android boot v4).

## Toolchain

Chooses `CROSS` if set, else `aarch64-linux-gnu-`, else clang/LLD
(`LLVM=1 LLVM_IAS=1`). CI uses `gcc-aarch64-linux-gnu`.

## Outputs

`work/mainline/out/`: `boot-mainline.img`, `Image.gz`, `mt6789-t1101.dtb`,
`config`, `SHA256SUMS`. CI uploads the directory; artifact retention 30 days.

## Reproducing

```sh
git clone https://github.com/Muchyutaka/omarchy-t1101.git
cd omarchy-t1101
git checkout mainline
mainline/scripts/build-t1101.sh boot
```

Changing the DTB requires `image`/`boot`, not just `dtbs`, because it is
embedded in the kernel.

## Current debug state

The latest source includes framebuffer boot markers. They are diagnostics; see
`debugging-qemu.md`. The latest CI artifact is run `51965920247`, boot image
SHA-256 `75cc85fa46349df85edabbbfc7d598c144a8897215eccb9c4ed6baf510742466`.
