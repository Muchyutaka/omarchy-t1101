# TECNO MegaPad 11 (T1101) / Morpheus safety rules

**No flashing has been authorized or performed.** These rules are the gate before any future device write. The connected ROM, active slot, partition labels, and partition sizes must be re-read live; old notes are not evidence of the tablet's current state.

## Required before any write

1. Boot the tablet into ROM 2 / HyperOS with the expected Morpheus LK and root access available.
2. Run `boot/preflight-and-backup.sh` (host ADB mode) or `boot/preflight-and-backup.sh --local` in rooted Termux.
3. Copy the preflight output off-device and retain `state.txt`, `SHA256SUMS`, `preflight.log`, and the partition table. Separately create and verify a full off-device backup of every user-data partition that must be preserved; the preflight script does not copy the full `m2_userdata`.
4. Confirm the ROM2/Morpheus naming and exact live byte sizes for `m2_boot`, `m2_userdata`, and shared `init_boot_b`. Confirm Main is slot `a` and that the Linux root image fits `m2_userdata`.
5. Re-read the live `m2_super` mapping and metadata during preflight before relying on any super partition access. The stock ROM's `super.img` metadata was audited off-device (slot 0: `vendor_a` at `0xfb400000`, `vendor_dlkm_a` at `0x135700000`); Linux mounts those extents read-only at runtime and never writes `m2_super`.
6. Review every flashing command against the live partition map. If any name or size differs, stop.

Do not flash while any prerequisite is incomplete. Do not rely on the older IPlay documentation or its `boot_a`/`userdata` commands.

## Planned write scope, only after the gate

From ROM2/fastboot, the planned Main Linux boot uses:

- `m2_userdata` — ext4 Omarchy root filesystem; **this erases the data in that partition**.
- `init_boot_b` — shared scratch partition containing the raw stage1 newc cpio. It is not ROM2's `m2_init_boot`; verify it is the expected 8 MiB shared partition before writing.
- `m2_boot` — rebuilt GKI boot image, written last.

No other partition is in scope. In particular, never write `m2_super`, `m2_vendor_boot`, `m2_dtbo`, `m2_metadata`, `m2_vbmeta*`, `boot_b`, `vendor_boot_b`, `dtbo_b`, `vbmeta*`, `lk`, `preloader`, modem, TEE, NVRAM/NVDATA, logo, persist, or misc. Preserve HyperOS, Morpheus LK, and all other A/B partitions.

When Linux is booted as Main, Android partition labels may appear under normal names such as `super` and `userdata`. The `m2_*` names are for ROM2/fastboot context; never substitute names without fresh evidence.

## Recovery

The preferred rollback source is the **original stock `boot.img` extracted from the stock TECNO ROM archive**, not an image rebuilt from the stock kernel. Keep a verified copy off-device. A rollback command must target the live Main boot partition name from fastboot and must not touch the Morpheus LK or other shared partitions.

No rollback command is supplied here until the live preflight confirms fastboot naming and the device backups are complete.

## Known unresolved evidence

- An earlier report saw nonzero `m2_super` data but no valid `lpdump` metadata; that observation has not been reconciled with the stock ROM `super.img` audit. Treat the live partition as unverified until preflight captures its mapping and metadata on the device.
- No device is currently connected, so the partition table, hashes, active slot, and Morpheus mapping have not been re-captured. Compare them against the documented partition list before any write.
- The kernel and root filesystem have not been boot-tested on a T1101 in this work session.
