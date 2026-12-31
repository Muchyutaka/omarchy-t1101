# Master initramfs, boot and recovery implementation

Branch: `master` (vendor-kernel Omarchy).

## Boot chain

```text
LK -> boot_a (Android boot v4, empty Android ramdisk)
   -> kernel /linuxinit (stage0, embedded initramfs)
   -> mount proc/sys/dev, load vendor modules
   -> init_boot_b raw newc cpio -> /stage1/init
      or built-in /omarchy/libexec/init-main
   -> mount PARTNAME=userdata, switch_root to /sbin/init
```

Kernel image is built by `kernel/build.sh` with `CONFIG_INITRAMFS_SOURCE` and
`rdinit=/linuxinit`; `boot/mkboot.sh linux` puts it in boot v4.

## Stage0 (`initramfs/initramfs-src/linuxinit`)

- Mounts proc/sys/devtmpfs, logs `omarchy-stage0: alive` to kmsg.
- Arms a 60 s timer that reboots to bootloader if stage1 misses keep-alive.
- Loads `/lib/modules` modules per `modules.load` in dependency order.
- Finds `init_boot_b`; if newc magic `070701`, unpacks to `/stage1` and runs
  `/stage1/init`; otherwise runs built-in `/omarchy/libexec/init-main`.
- Never exits PID 1.

## Stage1 / init-main

- Idempotent mounts: proc/sys/dev/devpts/configfs/tmpfs.
- Starts USB debug gadget (NCM/ECM) as early as possible.
- Waits for `PARTNAME=userdata`/`omarchy-root`, mounts ext4 on `/newroot`.
- Moves `/dev /proc /sys`, `switch_root /newroot /sbin/init`.
- Failure: keeps PID 1 alive, logs to kmsg/pstore, optionally rescues/reboots.
- `AUTOREBOOT_SECS`/`no-autoreboot` control warm reboot to bootloader.

## Build

```sh
initramfs/fetch-alpine.sh
initramfs/build-reboot-bootloader.sh
python3 -I initramfs/build-initramfs.py
```

Outputs: `initramfs-builtin.cpio` (embedded), `initramfs.cpio.gz`,
`stage1.cpio` (≤8 MiB), `stage1-rescue.cpio`, `stage1-diag.cpio`. Implementation
details are in `initramfs/build-initramfs.py` and the comments in `linuxinit` /
`init-main`.

## USB rescue/debug

- Tablet `172.16.42.1`; host `172.16.42.2`; NCM/ECM gadget.
- Initramfs rescue telnet port 23 (`rescue-shell`); rootfs SSH port 22.
- `bin/continue-boot` retries boot; `reboot-bootloader` is a static helper.
- Do not leave rescue mode available to an untrusted USB host. Credentials are
  documented only in `docs/INSTALL.md`; do not duplicate them.

## Observability

- kmsg → ramoops/pstore is the primary no-serial console.
- `/run/initramfs.log` and `/run/omarchy/progress` keep stage progress.
- `docs/T1101-SAFETY.md` covers rescue/rollback; `docs/FLASHING.md` covers
  writes. Never flash outside this branch's documented procedure.
