# Master build and CI implementation

Branch: `master` (vendor-kernel Omarchy).

## Local build pipeline

```sh
# kernel + boot image
boot/fetch-mkbootimg.sh
kernel/build.sh fetch
kernel/build.sh config build verify dist
boot/mkboot.sh linux

# initramfs
initramfs/fetch-alpine.sh
initramfs/build-reboot-bootloader.sh
python3 -I initramfs/build-initramfs.py

# rootfs (root/qemu binfmt)
connectivity/prepare-build.sh
CLANG_DIR="$PWD/work/kernel/clang/r416183b" connectivity/build.sh
CLANG_DIR="$PWD/work/kernel/clang/r416183b" connectivity/tests/build-test.sh
OUT="$PWD/power/out" CC=aarch64-linux-gnu-gcc sh power/src/build-fgd.sh
sudo rootfs/build-rootfs.sh
```

Outputs:

- `work/kernel/dist/`: `Image`, `Image.gz`, `System.map`, `vmlinux.symvers`,
  config, ABI reports, `SHA256SUMS`.
- `work/boot/boot-linux.img`: Android boot v4 candidate.
- `work/initramfs/out/`: built-in/stage1/rescue/diag cpios.
- `work/rootfs/out/`: ext4 and sparse rootfs images, metadata, checksums.

## Kernel build details

`kernel/build.sh` subcommands: `fetch`, `config`, `build`, `verify`, `dist`.
It pins AOSP common kernel and clang revisions, applies the stock config and
T1101 overrides, keeps KASAN/full LTO/CFI for ABI compatibility, embeds the
initramfs, builds `Image`, checks vendor symbol CRCs, and emits the boot image
inputs. See `docs/02-kernel.md` and `docs/IMPLEMENTATION.md` for the full layout.

## Rootfs build details

`rootfs/build-rootfs.sh` requires root and qemu-aarch64 binfmt. It fetches the
Arch Linux ARM tarball, installs Omarchy/packages in a chroot, applies
`rootfs/overlay/`, `rootfs/onboard/`, `omarchy/`, `connectivity/`, `power/`, and
`graphics/` deployment, then creates ext4/sparse images. It refuses to overwrite
an existing tree.

## GitHub Actions

| Workflow | Purpose | Artifact |
| --- | --- | --- |
| `.github/workflows/kernel.yml` | GKI 5.10.237 build + ABI/oracle verification + boot image | `omarchy-t1101-kernel` |
| `.github/workflows/rootfs.yml` | Arch/Omarchy rootfs ext4+sparse build | rootfs transfer artifacts |
| `.github/workflows/helpers.yml` | Static `fgd-kernel-mode` + offline power tests | `omarchy-t1101-helpers` |

Workflows are manual (`workflow_dispatch`). Cache keys cover kernel source,
clang, CI downloads, Alpine/musl and rootfs archives. Artifacts are retained 30
days.

The mainline workflow is separate and only on the `mainline` branch. Do not
use it for master builds.

## Build safety

- These scripts only create files; none flash the tablet.
- Flashing is a separate, explicit step documented in `docs/FLASHING.md`.
- Verify image sizes, checksums and partition names before any write.
