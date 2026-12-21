# T1101 device facts and required backups

This page is for the TECNO MegaPad 11, model T1101 (MT6789/MT8781), using Morpheus multiboot. It replaces the unrelated Alldocube/iPlay notes that were present in the initial scaffold.

## Current evidence

- Stock Android identifies the device as T1101 / MegaPad 11; platform is MediaTek MT6789/MT8781.
- Stock Android kernel: Android 12 GKI 5.10.237, build 14119954.
- Stock `boot.img`, `vendor_boot.img`, `vendor_dlkm`, `dtbo.img`, vendor EROFS and modules were collected previously under the local, ignored `work/t1101/` directory. They are proprietary and must not be committed or published.
- Morpheus LK image supplied for the project is `../lk-t1101-2.1-gptfix.img`; do not overwrite or flash it as part of this port.
- Live preflight on 2026-12-21 found Main running with normal names (`boot_a`, `userdata`, `super`) and ROM 2 (HyperOS) as `m2_*`. The Morpheus author confirmed every `m2_*` partition belongs to ROM 2.

## Mandatory live backup

No device is currently connected, and no live Morpheus backup/preflight has been completed in this session. Before any future write:

```sh
boot/preflight-and-backup.sh
```

This uses ADB and root on the Android device, reads partition metadata and hashes, saves small critical partition images and large-partition head/tail samples, and mirrors the result to `/sdcard/Download/`. To run directly from rooted Termux:

```sh
boot/preflight-and-backup.sh --local
```

Move the backup directory off the tablet before proceeding. Check `state.txt`, `preflight.log`, `SHA256SUMS`, active slot, all byte sizes, and that Main owns the normal names. If the script reports missing names, failed reads, mismatched model, or any unexpected size, stop and investigate. Do not use the script's output as authorization to flash by itself.

**Important:** this preflight intentionally does not copy Main's full `userdata` (about 125 GiB) or either `super`. It records head/tail, filesystem metadata, and full `super`/`m2_super` hashes. Before replacing Main's `userdata`, back up everything you need from it off-device. A successful preflight alone is not that backup.

## Do not assume

- Do not use iPlay/T811M model details, partition maps, kernel version 5.10.149, or any `boot_a`/`userdata` fastboot recipe from archived notes.
- Never write any `m2_*` partition: they are ROM 2 (HyperOS).
- Do not flash the supplied LK image, any `vendor_boot`, `dtbo`, `vbmeta`, `super`, preloader, modem, TEE, NVRAM/NVDATA, persist, logo, misc, or other shared partition.
- Do not flash anything until the complete preflight and backup are reviewed and the boot/rootfs artifacts have passed validation.

See [`T1101-SAFETY.md`](T1101-SAFETY.md) for the exact planned write scope and recovery gate.
