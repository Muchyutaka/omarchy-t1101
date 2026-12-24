# T1101 / Morpheus safety rules

These rules apply before any write to the tablet. Read the live state instead of
trusting old notes: connected ROM, active slot, partition names, and sizes.

## Before any write

1. Boot Android into **ROM 2 / HyperOS** with the expected Morpheus LK and root
   access available. In this state ROM 2 owns the normal names and Main is
   parked as `m2_*`, so `m2_boot.img` is Main's rollback boot image. Run
   `boot/preflight-and-backup.sh` (host ADB mode) or
   `boot/preflight-and-backup.sh --local` in rooted Termux; the script exits 3
   unless it sees this ROM-2-active state.
2. Move the preflight output off-device and keep `state.txt`, `SHA256SUMS`,
   `preflight.log`, and the partition table. The script does not copy Main's
   full `m2_userdata` (~125 GiB); back up anything needed from it separately.
   The output is sensitive: dumps of `modem`, `tee`, `nvram`, `nvdata`,
   `persist` and similar partitions contain IMEI/MEID, calibration data,
   MAC addresses and serials. Store it privately and never commit, upload,
   publish or attach it to a bug report.
3. Before flashing, confirm Main is active in fastboot
   (`fastboot oem rom list` shows `1: Main, active`), on slot `a`, and check the
   live byte sizes for Main's `boot_a`, Main's `userdata`, and shared
   `init_boot_b` against the sizes recorded in the preflight.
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

## Rescue mode telnet (passwordless root)

In the initramfs, the USB gadget watcher starts `telnetd` on the private USB
link: tablet `172.16.42.1`, host `172.16.42.2`, port 23, with `rescue-shell`
giving a **root shell with no password** (`USB_GADGET_TELNET=1` in
`initramfs/initramfs-src/init-main`). This is intended only for local USB
rescue when boot fails; anyone with physical USB access to the tablet gets root
in that state, so do not leave the tablet in rescue or connect it to an
untrusted host. Run `continue-boot` to retry the boot; on a successful
`switch_root` the initramfs helpers, including `telnetd`, are stopped and the
running Linux system uses key-only root SSH over the same USB link instead.

## Recovery

The rollback source is Main's original boot image captured by the preflight
while **ROM 2 was active** (stored locally in
`../work/preflight-main/m2_boot.img`, `m` = parked Main) or the stock TECNO
`boot.img`. Never restore Main from a `boot_a.img` captured while ROM 2 is
active: with ROM 2 active, normal names belong to ROM 2, so that image is ROM
2's boot. With Main active:

```sh
fastboot flash boot_a /path/to/m2_boot.img
```

Restoring Android's `userdata` requires a factory reset from TECNO recovery with
Main active. Never wipe from ROM 2.
