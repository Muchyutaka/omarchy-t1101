# Install T1101 Linux from scratch

This guide covers the whole path for a TECNO MegaPad 11 (T1101):

1. Set up Morpheus multiboot with Android in ROM 2.
2. Take a read-only preflight backup of Main's original boot and data.
3. Build the kernel and rootfs with GitHub Actions (fork) or locally.
4. Flash Linux to Main and boot it.
5. Roll back to Android if needed.

Read [T1101-SAFETY.md](T1101-SAFETY.md) first. The procedure only writes
Main's `userdata` and `boot_a` while Main is active; never flash a prefixed
(`m2_*`, `r2_*`) partition, `super`, or a shared partition.

## How Morpheus names partitions

Morpheus gives the normal partition names to the **active** ROM. The parked
Main gets `m2_*`, and the extra ROM 2 gets `r2_*`:

| What's on the phone | Main (ROM 1) active | ROM 2 active |
|---|---|---|
| Main's partitions | `boot_a`, `super`, `userdata`… | `m2_boot`, `m2_super`, `m2_userdata`… |
| ROM 2's partitions | `r2_boot`, `r2_super`… | `boot_a`, `super`, `userdata`… |

So the preflight runs with **ROM 2 active**: Main is `m2_*`, and
`m2_boot.img` is Main's rollback image. Flashing Linux runs with **Main
active**, using the normal `boot_a` and `userdata` names. Never flash an
`m2_*` or `r2_*` partition.

## What you need

- TECNO MegaPad 11 (T1101, MT6789/MT8781), bootloader unlocked, with working
  `adb` and `fastboot` on the host.
- Morpheus 2.1 installed on the T1101, running from slot `a`, with two ROM
  slots: **Main** (the target for Linux) and **ROM 2** (Android, kept
  untouched).
- Root access in the Android ROM used for the preflight (`su` from
  KernelSU/Magisk, or `adb root` on a userdebug build), or rooted Termux with
  a local copy of this repo.
- A Linux host (Ubuntu/Debian is the tested build environment) with:
  - `git`, `python3`, `adb`, `fastboot`;
  - about 25-30 GB free disk space for source, builds and artifacts;
  - 16 GB RAM recommended for the kernel build (full LTO);
  - root/sudo and `qemu-aarch64` binfmt for a local rootfs build.

The GitHub Actions route needs only a browser/GitHub account and the flashing
host; no local compiler toolchain and no SSH key or repository secret.

## 1. Install Morpheus (one-time prerequisite)

Morpheus lives in the bootloader (`lk`) and replaces it. A wrong image or a
bad flash can brick the tablet. This repository does **not** bundle the
Morpheus image; it is a separate project:

- Upstream: <https://github.com/Fluffycakes212/morpheus>
- Install guide: <https://github.com/Fluffycakes212/morpheus/blob/main/docs/install.md>
- Adding a second ROM: <https://github.com/Fluffycakes212/morpheus/blob/main/docs/add-a-rom.md>
- T1101 port notes: <https://github.com/Fluffycakes212/morpheus/blob/main/source/docs/T1101_PORT.md>

Download the official T1101 release `morpheus-2.1-t1101.bin` from the
Morpheus Releases page and verify its checksum against the release
`SHA256SUMS`. In this workspace the tested local copy is
`../lk-t1101-2.1-gptfix.img` (ignored, never commit it).

Summary of the upstream install steps (the upstream page is authoritative):

1. Back up your current `lk_a` and `lk_b` first, and keep the copies
   off-device. Without a working LK, fastboot/recovery can be unavailable.
2. Boot Android and check the active slot:
   ```sh
   adb reboot bootloader
   fastboot getvar current-slot
   ```
3. Flash Morpheus only to the active slot (`lk_a` for slot `a`; multi-boot
   works from slot `a` only):
   ```sh
   fastboot flash lk_a morpheus-2.1-t1101.bin
   fastboot reboot
   ```
   If your tablet was on a stock LK rather than Fenrir, read the upstream
   install page's warnings about the boot state and data format.
4. Once Android boots normally, you may flash the other LK slot as well if you
   want Morpheus on both slots.
5. Never flash a stock `lk`, a stock OTA/ROM zip containing an LK, or use the
   ROM's Settings factory reset over Morpheus.

This step is not part of the Omarchy install. Once Morpheus is installed, do
not touch `lk_a`/`lk_b` again when installing or updating Linux.

### Add a second ROM (if you do not already have ROM 2)

This repo's reviewed preflight gate expects the tested layout: **ROM 2
(Android) active with Main parked as `m2_*`**, so booting ROM 2 is how
the rollback image and partition evidence are captured.

1. In the Morpheus boot menu (volume keys move, power selects) go to
   **Select ROM > ROM storage > Split storage**. **The first split erases
   Main's Android data**; back up anything you need first. A FAT32 microSD
   card and working buttons are required by its menu.
2. Boot the **Fastboot** entry in Morpheus, connect USB, run the upstream
   `morpheus-installer.zip` installer (`morpheus.sh` on Linux) and add an
   Android ROM zip to an empty slot (ROM 2).
3. In Morpheus choose **Select ROM > ROM 2 > Switch** and boot Android once.
   Keep this ROM healthy; it is your untouched fallback after Linux is
   installed.

If you already have Morpheus with Main plus a working ROM 2, skip to step 2.

## 2. Preflight and backup (do this in ROM 2)

Boot **ROM 2** with root available and connect USB. Verify `adb devices`
shows the tablet, then run from the repo root:

```sh
boot/preflight-and-backup.sh
```

Or, on the tablet with rooted Termux:

```sh
boot/preflight-and-backup.sh --local
```

The script is read-only with respect to block devices. It expects ROM 2 active
(normal names belong to ROM 2, Main is `m2_*`) and exits `3` otherwise.
It records partition names/sizes/state, dumps the small critical partitions
(including `m2_boot.img`, Main's rollback boot image), and hashes the large
partitions without dumping them in full.

Before continuing:

- Copy the whole backup directory off-device and keep it private: it contains
  IMEI/MEID, calibration, Wi-Fi/Bluetooth MACs and serial numbers. Never
  commit, upload or attach it to an issue.
- Read `README.txt`, `state.txt`, `preflight.log` and `SHA256SUMS`. Confirm
  there are no failed reads, the model/names/sizes match the T1101, and
  `m2_boot.img` is present.
- Back up anything needed from Main's `userdata` separately; flashing Linux
  overwrites it and the script does not copy its ~125 GiB.

## 3. Build the images

You need two artifacts:

- Kernel/boot: `boot-linux.img` from `omarchy-t1101-kernel`.
- Root filesystem: `omarchy-t1101-rootfs.sparse.img` from
  `omarchy-t1101-rootfs`.

Choose **one** build route.

### Route A: fork and use GitHub Actions (recommended)

1. Fork this repository on GitHub.
2. In your fork open **Actions**. If fork actions are disabled, click the
   button to enable them. All workflows are manual (`workflow_dispatch`), so
   pushing does not run builds.
3. Run **Build T1101 GKI 5.10.237**:
   - select the workflow, click **Run workflow** on `master`;
   - wait for a green run (about 1-3 hours; the kernel build is the long one);
   - open the run and download the artifact `omarchy-t1101-kernel` (contains
     `boot-linux.img`, `stage1*.cpio`, kernel `dist/*`, and `SHA256SUMS`).
4. Run **Build T1101 Omarchy rootfs**:
   - select the workflow, click **Run workflow** on `master`;
   - wait for a green run;
   - download the artifact `omarchy-t1101-rootfs` (contains
     `omarchy-t1101-rootfs.sparse.img`, `IMAGE-METADATA.txt`,
     package/version manifests, connectivity binaries, and `SHA256SUMS`).
5. Optional: **Build T1101 userspace helpers** builds standalone
   `fgd-kernel-mode` and runs its offline tests. The rootfs workflow already
   builds what the image needs, so this is not required for installation.
6. Extract the downloaded artifact zips on the host and verify them:
   ```sh
   (cd omarchy-t1101-kernel && sha256sum -c SHA256SUMS)
   rootfs/verify-artifact.sh /path/to/extracted/omarchy-t1101-rootfs
   ```
   The artifact retention is 30 days; download them after each successful run.
   No SSH key, repository secret or personal key is needed for these builds.

The workflows download pinned sources, the kernel toolchain and the ALARM
archive themselves. Root `run` steps inside the workflow use GitHub's Ubuntu
runner.

### Route B: build locally

Local builds reproduce the workflows. Use an x86_64 Linux host; root/sudo is
needed for the rootfs chroot and image creation.

Install host packages (Ubuntu/Debian names, matching the workflows):

```sh
sudo apt-get update
sudo apt-get install -y \
  build-essential bc bison flex libssl-dev libelf-dev curl git cpio lz4 kmod \
  fakeroot e2fsprogs android-sdk-libsparse-utils libarchive-tools \
  qemu-user-binfmt binfmt-support openssl gnupg ca-certificates zstd \
  python3 gcc-aarch64-linux-gnu
sudo update-binfmts --enable qemu-aarch64
```

Kernel, initramfs and boot image:

```sh
boot/fetch-mkbootimg.sh
kernel/build.sh fetch
initramfs/fetch-alpine.sh
initramfs/build-reboot-bootloader.sh
python3 -I initramfs/build-initramfs.py
kernel/build.sh config build verify dist
boot/mkboot.sh linux
```

Outputs:

- `work/boot/boot-linux.img`
- `work/initramfs/out/stage1.cpio` (and `stage1-rescue.cpio`,
  `stage1-diag.cpio`)
- `work/kernel/dist/SHA256SUMS` and kernel `Image`, `Image.gz`, config/ABI
  reports

Rootfs image (run from the repo root, after the kernel step has fetched the
clang toolchain or let `prepare-build.sh` fetch it):

```sh
connectivity/prepare-build.sh
CLANG_DIR="$PWD/work/kernel/clang/r416183b" connectivity/build.sh
OUT="$PWD/power/out" CC=aarch64-linux-gnu-gcc sh power/src/build-fgd.sh
export ROOTFS_SIZE=16G
sudo --preserve-env=ROOTFS_SIZE rootfs/build-rootfs.sh
```

Outputs are in `work/rootfs/out/`: `omarchy-t1101-rootfs.sparse.img`,
`omarchy-t1101-rootfs.ext4`, `IMAGE-METADATA.txt`, and `SHA256SUMS`. The build
refuses to overwrite an existing `work/rootfs/tree`; move your old build tree
aside before rebuilding. No SSH key is required; fresh images use password SSH
(`admin` for `root` and `hypr`, change after first boot).

To run the same artifact verification locally, assemble the same directory
layout as the workflow:

```sh
mkdir -p work/rootfs/artifact
cp work/rootfs/out/omarchy-t1101-rootfs.sparse.img \
  work/rootfs/out/IMAGE-METADATA.txt \
  work/rootfs/omarchy-packages.txt work/rootfs/omarchy-versions.txt \
  connectivity/out/mtk-wmt-init connectivity/out/mtk-bt-bridge \
  work/rootfs/artifact/
(cd work/rootfs/artifact && sha256sum * > SHA256SUMS)
rootfs/verify-artifact.sh work/rootfs/artifact
```

## 4. Flash Linux to Main

Files to carry to the flashing host:

| File | Target |
|---|---|
| `omarchy-t1101-rootfs.sparse.img` | `userdata` (Main) |
| `boot-linux.img` | `boot_a` (Main) |
| preflight backup containing `m2_boot.img` | rollback only; never flash during install |

**Select Main in Morpheus** and let it boot. Then:

```sh
adb reboot bootloader
fastboot devices
fastboot oem rom list            # must show "1: Main, active"
fastboot getvar current-slot     # expect: a
```

Confirm the live partition map/sizes match the preflight and only proceed if
Main is active on slot `a`:

```sh
fastboot flash userdata omarchy-t1101-rootfs.sparse.img
fastboot flash boot_a   boot-linux.img
fastboot reboot
```

Flashing `userdata` erases Main's Android data. Do not flash `m2_*`/`r2_*`,
`super`, `vendor_boot`, `dtbo`, `vbmeta*`, `metadata`, `lk`, `preloader`,
modem, TEE, NVRAM/NVDATA, logo, persist, or misc. `init_boot_b` is optional
scratch and is left zeroed by this install; stage0 falls back to the built-in
init.

If the tablet does not boot, see [FLASHING.md](FLASHING.md) for rollback and
the rescue notes in [T1101-SAFETY.md](T1101-SAFETY.md).

## 5. First boot and access

The first boot grows the ext4 rootfs to fill Main's `userdata` and starts
Omarchy/Hyprland. To reach the tablet over USB:

```sh
tools/host-usbnet.sh --wait
ping 172.16.42.1
tools/tablet          # root SSH over USB; password: admin
```

Fresh images autologin as `hypr` with password `admin`; `root` SSH also uses
`admin`; `alarm` is locked. **Change both passwords immediately:**

```sh
passwd                # as hypr
sudo passwd root
```

The initramfs rescue shell also exposes passwordless root telnet on
`172.16.42.1:23` when Linux fails to boot (`continue-boot` retries boot). Only
use it on a trusted USB host; telnet stops once Linux starts.

## 6. Rollback

With Main active in fastboot, restore Main's original boot image from the
ROM-2-active preflight:

```sh
fastboot flash boot_a /path/to/preflight/m2_boot.img
```

Do not use a `boot_a.img` captured while ROM 2 was active: that is ROM 2's
boot image. Reinstalling Android's `userdata` needs a factory reset from TECNO
recovery with Main active (never from ROM 2), or restoring a stock Android
image; the preflight does not back up Main's full `userdata`.

## Common issues

- **Preflight exits 3**: you are not in ROM 2 with the expected Morpheus
  names (`m2_*` for Main), or the tablet is not running the T1101 Morpheus LK.
  Re-check the active ROM and LK; do not force the flash.
- **GitHub Actions button missing**: enable Actions for your fork; the
  workflows are manual only.
- **Local rootfs build complains about missing connectivity binaries**:
  run the `connectivity/prepare-build.sh` and `connectivity/build.sh` steps
  above before `build-rootfs.sh`.
- **Rootfs build refuses an existing tree**: move `work/rootfs/tree` aside
  and rerun.
- **Boot fails after flashing**: restore `boot_a` from `m2_boot.img` while
  Main is active in fastboot, then re-run the preflight gate before retrying.
