# T1101 build workflow

Build components through GitHub Actions. Local scripts are for inspection or controlled reproductions; do not build on the tablet.

## Kernel

Dispatch `.github/workflows/kernel.yml`. The successful kernel run `50810578535` passed:

- exact pinned GKI source/toolchain checks;
- stock-vs-built symbol ABI comparison (7,261 identical, no missing/changed symbols);
- vendor module CRC oracle (2,336 symbols, no missing/changed CRCs);
- Android boot image and stage1 size checks.

The local copy of that action artifact is `../work/kernel-artifact-latest/`. Verify `SHA256SUMS` before using any item. This kernel has booted on the T1101.

## Omarchy 4.6.1 root filesystem

Dispatch `.github/workflows/rootfs.yml`. It:

1. Fetches the pinned ALARM aarch64 bootstrap archive and verifies SHA-256, MD5, and the Arch Linux ARM signature.
2. Registers QEMU aarch64 binfmt, installs packages in a chroot, authenticates the Omarchy repository, pins `omarchy` and `omarchy-settings` to 4.6.1, and installs the Omarchy aarch64 default package composition. Current package aliases are resolved explicitly: `nvim` → `neovim`, `dotnet-runtime` → `dotnet-runtime-bin`.
3. Builds the static aarch64/musl MediaTek Wi-Fi/Bluetooth helpers and runs the userspace tests.
4. Builds `fgd-kernel-mode`, installs the T1101 bring-up and fixes from `rootfs/configure-rootfs.sh` (including the patched `upowerd` and prebuilt GPU payload), creates an ext4 root filesystem, and converts it to an Android sparse image. `orphan_file` and `metadata_csum_seed` are disabled for the target 5.10 kernel; the first Linux boot grows the filesystem to the userdata partition.
5. Uploads the rootfs image, metadata, package manifest, connectivity binaries, and SHA-256 manifest as `omarchy-t1101-rootfs`.

The rootfs workflow has completed successfully and the image boots on the T1101. Treat new artifacts as ready only after the workflow is green, checksums pass, and image metadata and contents are reviewed. After downloading an artifact, run:

```sh
rootfs/verify-artifact.sh /path/to/downloaded/omarchy-t1101-rootfs
```

It checks the manifest, image metadata/features, and key users, services, and configuration files with read-only `debugfs`. It does not mount or modify the image.

## Local verification notes

The host can verify the ALARM archive with:

```sh
ROOTFS_DL_DIR="$PWD/work/rootfs/dl" rootfs/fetch-alarm.sh
```

A rootfs build requires an ed25519 public key for root SSH (no key is shipped
in the repository). Set the repository secret `OMARCHY_TABLET_SSH_PUBKEY` for
GitHub Actions, or pass `OMARCHY_TABLET_SSH_KEY=/path/to/id_ed25519.pub` (or
`OMARCHY_TABLET_SSH_PUBKEY=<key text>`) to `rootfs/configure-rootfs.sh` for
local builds. The private key stays on your own machine.

A full rootfs build requires root, `qemu-aarch64` binfmt, `bsdtar`, `mke2fs`, and `img2simg`; the workflow installs these on an Ubuntu runner. Do not manually flash outputs. See [`T1101-SAFETY.md`](T1101-SAFETY.md) for the required live preflight and backup gate.
