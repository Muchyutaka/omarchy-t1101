# TECNO MegaPad 11 (T1101) / Morpheus safety rules

**No flashing has been authorized or performed.** These rules are the gate before any future device write. The connected ROM, active slot, partition labels, and partition sizes must be re-read live; old notes are not evidence of the tablet's current state.

## Required before any write

1. Boot the tablet into ROM 2 / HyperOS with the expected Morpheus LK and root access available.
2. Run `boot/preflight-and-backup.sh` (host ADB mode) or `boot/preflight-and-backup.sh --local` in rooted Termux.
3. Copy the preflight output off-device and retain `state.txt`, `SHA256SUMS`, `preflight.log`, and the partition table. Separately create and verify a full off-device backup of every user-data partition that must be preserved; the preflight script does not copy Main's full `userdata`.
4. Confirm Main is the active ROM (`fastboot oem rom list` shows `1: Main, active`), on slot `a`, and check exact live byte sizes for Main's `boot_a`, Main's `userdata`, and shared `init_boot_b`. With Main active, ROM 2 appears as `r2_*`; no prefixed (`m2_*`/`r2_*`) partition is ever a target.
5. Re-read Main's live `super` metadata during preflight. Stock and live Main `super` both place `vendor_a` at `0xfb400000` and `vendor_dlkm_a` at `0x135700000`; Linux mounts those extents read-only and never writes any `super`.
6. Review every flashing command against the live partition map. If any name or size differs, stop.

Do not flash while any prerequisite is incomplete. Do not rely on the older IPlay documentation or its `boot_a`/`userdata` commands.

## Planned write scope, only after the gate

With Main active in fastboot, the planned Linux install uses only Main's partitions plus shared scratch:

- `userdata` (Main) — ext4 Omarchy root filesystem; **this erases Main's Android data**.
- `init_boot_b` — shared scratch partition containing the raw stage1 newc cpio. It is not Main's `init_boot_a` or ROM 2's `r2_init_boot`; verify it is the expected 8 MiB shared partition before writing.
- `boot_a` (Main) — rebuilt GKI boot image, written last.

No other partition is in scope. In particular, never write any prefixed (`m2_*`/`r2_*`) partition, Main's `super`, `vendor_boot_a`, `dtbo_a`, `metadata`, `vbmeta*`, `boot_b`, `vendor_boot_b`, `dtbo_b`, `vbmeta*`, `lk`, `preloader`, modem, TEE, NVRAM/NVDATA, logo, persist, or misc. Preserve HyperOS, Morpheus LK, and all other A/B partitions.

Main owns the normal names whenever Main is the active ROM, both in Android and under Linux. If ROM 2 is ever active instead, the names change; stop and re-run preflight rather than substituting names.

## Recovery

The preferred rollback source is the **original stock `boot.img` extracted from the stock TECNO ROM archive**, not an image rebuilt from the stock kernel. Keep a verified copy off-device. A rollback command must target the live Main boot partition name from fastboot and must not touch the Morpheus LK or other shared partitions.

No rollback command is supplied here until the live preflight confirms fastboot naming and the device backups are complete.

## Known unresolved evidence

- The 2026-12-21 preflight was taken while **ROM 2** was active, so its `boot_a`/`super` copies are ROM 2's, not Main's. Take a fresh read-only preflight **with Main active** for Main's rollback `boot_a` and to verify Main's `vendor_dlkm` against the rebuilt kernel.
- No device is currently connected, so the partition table, hashes, active slot, and Morpheus mapping have not been re-captured. Compare them against the documented partition list before any write.
- The kernel and root filesystem have not been boot-tested on a T1101 in this work session.
