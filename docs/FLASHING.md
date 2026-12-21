# T1101 Linux deployment (flashing procedure)

**STATUS: NOT AUTHORIZED YET.** This procedure is exact but must not be run
until (1) the kernel and rootfs CI artifacts are green and verified, (2) the
tablet is connected and booted into **Main** (the active TECNO ROM), and (3)
the read-only preflight and a separate full off-device backup of **Main's**
userdata have been reviewed. No device writes have been performed in this
work session.

## Confirmed partition ownership (Morpheus on this tablet)

The ROM creator confirmed: **any name with the `m2_` prefix belongs to ROM 2
(HyperOS)**. It must not be written.

| Partition | Device | Owner | Use |
|---|---|---|---|
| `userdata` | `sdc78` | **Main (TECNO), currently running** | Linux rootfs goes here |
| `boot_a` | `sdc69` | **Main** | Linux boot image goes here |
| `init_boot_b` | `sdc57` | shared `_b` scratch | raw stage1 cpio |
| `super` | `sdc77` | Main | read-only vendor/vendor_dlkm at runtime |
| `m2_userdata` | `sdc67` | **ROM 2 / HyperOS** | **never write** |
| `m2_boot` | `sdc33` | **ROM 2 / HyperOS** | **never write** |
| `m2_super` | `sdc63` | **ROM 2 / HyperOS** | **never write** |
| `m2_*` (all) | — | **ROM 2 / HyperOS** | **never write** |

Linux replaces **Main**. ROM 2 / HyperOS is left untouched.

## 0. Files

The transfer bundle at `work/transfer/t1101-linux/` contains:

| File | Flashed to | Purpose |
|---|---|---|
| `boot-linux.img` | `boot_a` | Rebuilt GKI 5.10.237 Image.gz with embedded stage0 |
| `stage1.cpio` | `init_boot_b` | Raw uncompressed newc cpio (≤ 8 MiB) |
| `rootfs.sparse.img` | `userdata` | 16 GiB ext4 Omarchy root as an Android sparse image |
| `main-boot_a-rollback.img` | rollback only | Main's live `boot_a` (current custom kernel), from preflight |
| `SHA256SUMS` | not flashed | Hashes of every transfer file |
| `KERNEL-SHA256SUMS.txt` | not flashed | Kernel CI manifest |
| `preflight-and-backup.sh` | not flashed | The read-only preflight script |
| `reference/lk-*.img` | **DO NOT FLASH** | Reference copy of the installed Morpheus LK |

On the host, verify first:

```sh
cd work/transfer/t1101-linux
sha256sum -c SHA256SUMS
```

## 1. Preflight (Main Android, root, ADB connected)

Run **before** rebooting to fastboot. It never writes block devices:

```sh
adb devices                       # one device, no "unauthorized"
adb root                          # or rooted shell; stop if this fails
cd work/transfer/t1101-linux
bash preflight-and-backup.sh ./preflight-$(date +%Y%m%d-%H%M%S)
```

Review `state.txt`, `preflight.log`, `partition-table.txt`, and `SHA256SUMS`.
Stop unless all of the following hold:

- Main (TECNO) is running with Morpheus LK; `m2_*` names exist for ROM 2.
- `userdata` (`sdc78`) and `boot_a` (`sdc69`) exist with the documented sizes.
- `init_boot_b` is the 8 MiB shared scratch partition.
- `super` (`sdc77`) carries Main's vendor extents and is read-only at runtime.

Make a **separate, verified, off-device backup** of Main's `userdata` before
overwriting it. The preflight only records metadata and small partitions; it
does not copy the full ~125 GiB userdata. ROM 2's `m2_userdata` is not in scope.

## 2. Copy artifacts to the device

```sh
adb shell mkdir -p /sdcard/Download/t1101-linux
adb push boot-linux.img    /sdcard/Download/t1101-linux/
adb push stage1.cpio       /sdcard/Download/t1101-linux/
adb push rootfs.sparse.img /sdcard/Download/t1101-linux/
adb push main-boot_a-rollback.img /sdcard/Download/t1101-linux/
adb push SHA256SUMS        /sdcard/Download/t1101-linux/
```

## 3. Enter fastboot and confirm Main is active

```sh
adb reboot bootloader
fastboot devices
fastboot oem rom list          # MUST show "1: Main, active"
fastboot getvar current-slot   # expect: a
```

If `Main` is not active, stop. Never write `m2_*` partitions.

## 4. Flash — Main only, three partitions

Order matters: userdata and stage1 first, boot last.

```sh
fastboot flash userdata    rootfs.sparse.img
fastboot flash init_boot_b stage1.cpio
fastboot flash boot_a      boot-linux.img
fastboot reboot
```

Do **not** flash `m2_userdata`, `m2_boot`, `m2_super`, `m2_vendor_boot`,
`m2_dtbo`, `m2_metadata`, `m2_vbmeta*`, `m2_init_boot`, any other `m2_*` name,
`lk`, `preloader`, modem, TEE, NVRAM/NVDATA, logo, persist, misc, or any other
shared partition.

## 5. First boot and access

Linux boots as Main. The USB debug gadget is `172.16.42.1/24`:

```sh
cd omarchy-t1101
tools/host-usbnet.sh --wait
ping 172.16.42.1
tools/tablet          # root SSH with the private key in ../work/keys/
```

Root is key-only; host keys are generated on first boot. `hypr` autologins with
no baked password. Set a password over USB SSH before enabling sudo or the
lock screen. First-boot units grow ext4 to fill Main's userdata and generate
SSH host keys.

## 6. Rollback to TECNO Main

From fastboot with Main active, restore only Main's boot from the live backup
taken during preflight (Main's current custom kernel):

```sh
fastboot flash boot_a main-boot_a-rollback.img
fastboot reboot
```

Main's userdata remains the Linux ext4 image, so Android on Main will not boot
normally until Main's data is reset. With Main active, use TECNO recovery's
"Wipe data/factory reset" (it formats Main's `userdata`/`metadata` only), or
restore a full backup if you made one. Never wipe or format from ROM 2, and
never touch any `m2_*` partition: ROM 2 / HyperOS is not involved.
