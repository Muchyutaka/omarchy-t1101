# T1101 / Morpheus safety rules

These rules apply before any write to the tablet. Read the live state instead of
trusting old notes: connected ROM, active slot, partition names, and sizes.

## Before any write

1. Run `boot/preflight-and-backup.sh` (host ADB mode) or
   `boot/preflight-and-backup.sh --local` in rooted Termux.
2. Move the preflight output off-device and keep `state.txt`, `SHA256SUMS`,
   `preflight.log`, and the partition table. The script does not copy Main's
   full `userdata` (~125 GiB); back up anything needed from it separately.
3. Confirm Main is active (`fastboot oem rom list` shows `1: Main, active`), on
   slot `a`, and check the live byte sizes for Main's `boot_a`, Main's
   `userdata`, and shared `init_boot_b`.
4. Review every command against the live partition map. If any name or size
   differs, stop.

## Write scope

With Main active in fastboot:

- `userdata` (Main) — ext4 Omarchy root. **Erases Main's Android data.**
- `boot_a` (Main) — rebuilt GKI boot image, written last.
- `init_boot_b` — shared scratch, left zeroed by the current install.

No other partition is in scope. Never write a prefixed (`m2_*`/`r2_*`)
partition, any `super`, `vendor_boot*`, `dtbo*`, `metadata`, `vbmeta*`, `lk`,
`preloader`, modem, TEE, NVRAM/NVDATA, logo, persist, misc, or inactive slot
partitions. Preserve HyperOS, Morpheus LK, and shared partitions.

Main owns the normal names whenever Main is the active ROM. If ROM 2 is active,
the names change; stop and re-run preflight instead of substituting names.

## Recovery

The rollback source is Main's original `boot_a` image captured while Main was
active (stored locally in `../work/preflight-main/m2_boot.img`, `m` = parked
Main) or the stock TECNO `boot.img`. With Main active:

```sh
fastboot flash boot_a main-boot-rollback.img
```

Restoring Android's `userdata` requires a factory reset from TECNO recovery with
Main active. Never wipe from ROM 2.
