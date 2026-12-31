# Mainline recovery and safety

## Hard rule

Never flash/wipe/write a tablet partition while working on mainline unless the
user explicitly approves it after a successful `fastboot boot` test and a
verified rollback path. `fastboot boot` loads into RAM only.

Forbidden writes: `super`, `vendor_boot*`, `dtbo*`, `vbmeta*`, `lk`,
preloader, modem/TEE, `nvram`, `nvdata`, `persist`, `metadata`, `misc`,
`m2_*`/`r2_*`, inactive slots.

If a write is ever approved: record live partition names/sizes, active slot,
and rollback checksum; do not rely on deleted local backups.

## Stock ROM retained

```text
Tecno-MegaPad-11-T1101-27.zip
size 6.3 GiB
sha256 b6036b918296e308d842110c3aaf0df414cd628b172084079c66826209852c2b
```

Member `boot.img`: Android boot v4, 67,108,864 bytes, kernel 19,659,735,
ramdisk 1,380,093, SHA-256
`cd5014801188c3cf846fa643b8939abdb82053920d9c9fa05caa0fb25c0267ef`.
This is stock Android/TECNO, **not** the current vendor Omarchy Linux `boot_a`.
Verify compatibility before any use.

## Current recovery situation

- Old `work/preflight-*` and `m2_boot.img` backups were deleted with `work/`.
- The tablet currently boots the vendor Omarchy Linux slot when mainline fails.
- There is no approved mainline flash image yet; milestone 1 must first boot
  via `fastboot boot`, expose USB/SSH, and pass the marker check.

## Fastboot test procedure (RAM only)

```sh
fastboot boot /absolute/path/to/boot-mainline.img
```

Success check:

```sh
ssh root@172.16.42.1 'uname -r; cat /proc/device-tree/chosen/void,dtb'
# 7.3.3-t1101 / t1101-m1
```

Failure (vendor Omarchy returns) means no userspace; power-cycle normally and
report. Do not run `fastboot flash`.

## Stock-ROM extraction

```sh
unzip -p Tecno-MegaPad-11-T1101-27.zip boot.img > boot.img
```

Keep the zip after local cleanup; it is the only retained stock artifact.
