# T1101 Linux deployment (flashing procedure)

**STATUS: NOT AUTHORIZED YET.** This procedure is exact but must not be run
until (1) the kernel and rootfs CI artifacts are green and verified, (2) a
tablet is connected and booted into ROM 2 / HyperOS, and (3) the read-only
preflight and the separate full off-device backups have been reviewed. No
device writes have been performed in this work session.

## 0. Files

After a successful CI run, the transfer bundle is assembled locally under
`work/transfer/t1101-linux/` with:

| File | Flashed to | Purpose |
|---|---|---|
| `boot-linux.img` | `m2_boot` | Rebuilt GKI 5.10.237 Image.gz with embedded stage0 |
| `stage1.cpio` | `init_boot_b` | Raw uncompressed newc cpio (≤ 8 MiB) |
| `rootfs.sparse.img` | `m2_userdata` | 16 GiB ext4 Omarchy root as an Android sparse image |
| `stock-boot.img` | rollback only | Original TECNO `boot.img` from the stock ROM |
| `SHA256SUMS` | not flashed | Hashes of every transfer file |
| `lk-t1101-2.1-gptfix.img` | **DO NOT FLASH** | Reference copy of the installed Morpheus LK |
| `preflight-and-backup.sh` | not flashed | The read-only preflight script |

Verify the bundle on the host before copying anything:

```sh
cd work/transfer/t1101-linux
sha256sum -c SHA256SUMS
```

## 1. Preflight (ROM 2, root, ADB connected)

Run this **before** rebooting to fastboot and before any write. It never writes
block devices:

```sh
adb devices                       # must show one device, no "unauthorized"
adb root                          # or use a rooted shell; if this fails, stop
cd work/transfer/t1101-linux
bash preflight-and-backup.sh ./preflight-$(date +%Y%m%d-%H%M%S)
```

Read `state.txt`, `preflight.log`, `partition-table.txt`, and `SHA256SUMS` from
the output directory. Stop unless all of the following hold:

- ROM 2 / HyperOS is running with the Morpheus LK.
- `m2_boot`, `m2_userdata`, and `m2_super` exist with the documented names.
- Main is slot `a`; `init_boot_b` exists and is about 8 MiB.
- `m2_userdata` is large enough for the 16 GiB root image.
- The live map matches `docs/T1101-SAFETY.md`; there are no unexpected names
  or sizes.

Make a **separate, verified, off-device backup** of everything you need from
`m2_userdata` and `m2_super`. The preflight script only records metadata and
small critical partitions; it does not copy the full ~93 GiB userdata.

## 2. Copy artifacts to the device

```sh
adb shell mkdir -p /sdcard/Download/t1101-linux
adb push boot-linux.img   /sdcard/Download/t1101-linux/
adb push stage1.cpio      /sdcard/Download/t1101-linux/
adb push rootfs.sparse.img /sdcard/Download/t1101-linux/
adb push stock-boot.img   /sdcard/Download/t1101-linux/
adb push SHA256SUMS       /sdcard/Download/t1101-linux/
```

If a `sha256sum` binary is available in the ROM shell, re-check there:

```sh
adb shell 'cd /sdcard/Download/t1101-linux && sha256sum -c SHA256SUMS'
```

## 3. Enter fastboot and confirm the live target

```sh
adb reboot bootloader
fastboot devices                  # must show the tablet serial
fastboot getvar current-slot      # expect: a
```

If the serial, slot, or partition names differ from the preflight, stop and
re-read the live map. Do **not** use `boot_a`, `userdata`, `boot_b`, or
`vendor_boot_b` from a ROM2/fastboot context.

## 4. Flash — only the three approved partitions

Order matters: userdata and stage1 first, boot last.

```sh
fastboot flash m2_userdata rootfs.sparse.img
fastboot flash init_boot_b stage1.cpio
fastboot flash m2_boot     boot-linux.img
fastboot reboot
```

Never flash `m2_super`, `m2_vendor_boot`, `m2_dtbo`, `m2_metadata`,
`m2_vbmeta*`, `lk`, `preloader`, modem, TEE, NVRAM/NVDATA, logo, persist, misc,
or any `_b` ROM2 partition. `init_boot_b` is shared scratch, not ROM2's
`m2_init_boot`.

## 5. First boot and access

The tablet should boot Linux from Main. The initramfs exposes a USB debug link
at `172.16.42.1/24`; configure the host side with:

```sh
cd omarchy-t1101
tools/host-usbnet.sh --wait
ping 172.16.42.1
tools/tablet          # root SSH with the private key in ../work/keys/
```

The root account is key-only; host keys are generated on first boot. The
`hypr` desktop account autologins with no baked password. Set a password over
USB SSH before enabling sudo or the lock screen. The first-boot units grow the
ext4 filesystem to fill `m2_userdata` and generate SSH host keys.

## 6. Rollback to Android Main

From fastboot, restore only the Main boot partition from the **original stock
ROM** image. Keep ROM 2 and all shared partitions untouched.

```sh
fastboot flash m2_boot stock-boot.img
fastboot reboot
```

Userdata remains the Linux ext4 image until you deliberately restore it from
the off-device backup; that is a separate, device-specific operation and is
intentionally not automated here.
