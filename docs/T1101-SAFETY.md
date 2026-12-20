# TECNO T1101 Morpheus safety model

## Must not change

When ROM 2 (HyperOS) is running, Main is exposed by `m2_*` names:

- `m2_boot`
- `m2_userdata`
- `m2_vendor_boot`
- `m2_dtbo`
- `m2_metadata`
- `m2_vbmeta*`
- `m2_super`

Do not modify the `m2_*` super/vendor/dtbo/metadata/vbmeta partitions. ROM 2 and all `_b` partitions are also out of scope.

## Linux writes

For a safe staged boot:

1. Back up read-only partitions and preflight the live partition table.
2. Place the uncompressed stage1 newc cpio on shared `init_boot_b`.
3. Replace the ext4 `m2_userdata` image only after backup and live layout verification.
4. Replace `m2_boot` last.

Only write `m2_boot`, `m2_userdata`, and `init_boot_b` after live verification. Keep the first successful Linux boots recoverable from fastboot.

## Super layout evidence

The active stock layout observed for T1101:

- `vendor_a`: `0xfb400000`, `0x3a243000`
- `vendor_dlkm_a`: `0x135700000`, `0x23b5000`

`m2_super` is nonzero but unreadable as liblp metadata in existing reports. Live first-1 MiB dumps and `lpdump.py` are required before any future logical-partition handling.
