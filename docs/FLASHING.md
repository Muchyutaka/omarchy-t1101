# T1101 Linux deployment (flashing procedure)

**STATUS: NOT AUTHORIZED YET.** Do not run any command here until (1) the
kernel and rootfs artifacts are verified, (2) Main's vendor modules are shown
to be compatible with the rebuilt kernel, (3) the partition mapping below is
re-confirmed live with Main active, and (4) the owner explicitly approves each step.

## Partition ownership (confirmed by the owner)

- Morpheus gives the **normal names** (`boot_a`, `userdata`, `super`, ...) to the **active ROM**.
- Confirmed on this tablet: with **Main** selected, `fastboot -w` erased Main's
  `userdata` and ROM 2 / HyperOS data was untouched.
| Active ROM | Main's partitions | ROM 2's partitions |
|---|---|---|
| Main | `boot_a`, `super`, `userdata`, ... | `r2_boot`, `r2_super`, `r2_userdata`, ... |
| ROM 2 | `m2_boot`, `m2_super`, `m2_userdata`, ... | `boot_a`, `super`, `userdata`, ... |

`m` = Main parked while another ROM runs; `r` = an inactive extra ROM; the digit
names the ROM that currently holds the normal names (Morpheus author, 2026-12-22).
- **Never flash any prefixed (`m2_*`, `r2_*`) partition.**

Therefore Linux is flashed **only while Main is the active ROM**, using the
normal names.

## 0. Files (`work/transfer/t1101-linux/`)

| File | Target | Purpose |
|---|---|---|
| `boot-linux.img` | Main's boot | Rebuilt GKI 5.10.237 kernel with embedded stage0 |
| `stage1.cpio` | `init_boot_b` (shared, unused) | Raw newc stage1 (≤ 8 MiB) |
| `rootfs.sparse.img` | Main's userdata | 16 GiB ext4 Omarchy root (Android sparse) |
| `main-boot-rollback.img` | rollback only | Main's live `boot_a`, from a preflight taken **with Main active** |
| `SHA256SUMS`, `KERNEL-SHA256SUMS.txt` | — | Checksums |
| `reference/lk-*.img` | **never flash** | Reference copy of Morpheus LK |

```sh
cd work/transfer/t1101-linux
sha256sum -c SHA256SUMS
```

## Flash (Main active only)

Select **Main** in Morpheus first and let it boot. Then:

```sh
adb reboot bootloader
fastboot devices
fastboot oem rom list            # MUST show "1: Main, active"
fastboot getvar current-slot     # expect: a
```

Only if Main is active:

```sh
fastboot flash userdata    rootfs.sparse.img
fastboot flash init_boot_b stage1.cpio
fastboot flash boot_a      boot-linux.img
fastboot reboot
```

Never flash any prefixed (`m2_*`, `r2_*`) partition, any `super`,
`vendor_boot`, `dtbo`, `vbmeta*`, `metadata`, `lk`, `preloader`, modem, TEE,
NVRAM/NVDATA, logo, persist, or misc partition.

## First boot and access

```sh
cd omarchy-t1101
tools/host-usbnet.sh --wait
tools/tablet          # root SSH (key in ../work/keys/)
```

## Rollback (Main only)

With Main active only: `fastboot flash boot_a main-boot-rollback.img`.
Main's userdata stays ext4 until Main is factory-reset from TECNO recovery
(with Main active). ROM 2 is never involved.

## Open questions before authorization

- Main's `vendor_dlkm` is a different build than the stock zip used for the
  kernel ABI check; module CRC compatibility must be verified.
- Rollback image and Main's `vendor_dlkm` must come from a preflight taken with Main active.
- Whether anything in ROM 2 uses the shared `init_boot_b`.
