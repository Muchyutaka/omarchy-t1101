# T1101 device facts and backups

The TECNO MegaPad 11 (T1101, MediaTek MT6789/MT8781) runs Morpheus multiboot.

## Facts

- Stock Android kernel: Android 12 GKI 5.10.237, build 14119954.
- Stock `boot.img`, `vendor_boot.img`, `vendor_dlkm`, `dtbo.img`, vendor EROFS
  and modules are in the local, ignored `work/t1101/` directory. They are
  proprietary and must not be committed or published.
- Morpheus LK is `../lk-t1101-2.1-gptfix.img`; do not overwrite or flash it as
  part of this port.
- Morpheus naming: the active ROM owns the normal names. With Main active,
  ROM 2 is `r2_*`; with ROM 2 active, Main is `m2_*`. Flash only with Main
  active.

## Backup

A read-only preflight taken while **ROM 2 / HyperOS was active** is kept in
`../work/preflight-main/`. In that state Main is parked as `m2_*`, so
`m2_boot.img` there is Main's original boot image and the rollback source.

Before any future write, boot Android into **ROM 2** and run a fresh preflight:

```sh
boot/preflight-and-backup.sh        # ADB from host
boot/preflight-and-backup.sh --local  # rooted Termux
```

The script expects ROM 2 to own the normal names and Main to own `m2_*`; it
exits 3 otherwise (including when run with Main active). Copy the output
off-device and check `state.txt`, `preflight.log`, `SHA256SUMS`, active slot,
byte sizes, and that `m2_boot.img` is present. If the script reports missing
names, failed reads, a mismatched model, or an unexpected size, stop and
investigate. Never restore Main from a `boot_a.img` captured while ROM 2 is
active: that is ROM 2's boot image.

The preflight does not copy Main's full `userdata` (~125 GiB) or either
`super`; it records head/tail, filesystem metadata, and full hashes. Back up
anything needed from Main's `userdata` separately before replacing it.

**Backups are sensitive.** The full small-partition dumps include `modem`,
`tee`, `nvram`, `nvdata`, `persist` and similar partitions, which hold
device-unique data: IMEI/MEID and other identifiers, radio and sensor
calibration, Wi-Fi/Bluetooth MAC addresses and serial numbers. Keep the backup
directory and its copies in private encrypted storage, never commit, upload,
publish or attach them to bug reports or issues.

## Never do

- Use iPlay/T811M partition maps, kernel 5.10.149, or archived
  `boot_a`/`userdata` recipes.
- Flash any prefixed (`m2_*`, `r2_*`) partition or any `super` partition.
- Flash the supplied LK image, `vendor_boot`, `dtbo`, `vbmeta`, preloader,
  modem, TEE, NVRAM/NVDATA, persist, logo, misc, or another shared partition.

See [T1101-SAFETY.md](T1101-SAFETY.md) and [FLASHING.md](FLASHING.md).
