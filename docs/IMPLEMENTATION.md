# T1101 master-branch implementation

This is the implementation-level reference for the **`master`** branch: the
working Omarchy Linux installation on the TECNO MegaPad 11 (T1101, MT6789 /
MT8781) using the rebuilt vendor GKI kernel. The separate Linux 7.3.3 mainline
port is only on the `mainline` branch and is described by
`HANDOFF-T1101-MAINLINE.md` / `mainline/IMPLEMENTATION.md` there.

If you only read one thing, read `HANDOFF-T1101-MASTER.md`; this file explains
the cross-cutting architecture. Subsystem implementation manuals:

- [Audio](06-audio.md)
- [Graphics/display/GPU](07-graphics.md)
- [Touch and tablet UI](08-touch-and-ui.md)
- [Power, charger and battery](09-power-battery.md)
- [Wi-Fi/Bluetooth](10-connectivity.md)
- [Initramfs, boot and recovery](11-initramfs-recovery.md)
- [Build and CI](12-build-and-ci.md)
- Existing deep dives: [device/backups](01-device-and-backups.md),
  [kernel](02-kernel.md), [boot/rootfs](03-boot-and-rootfs.md),
  [Omarchy](04-omarchy.md), [Wi-Fi/BT](05-wifi-bluetooth.md),
  [install](INSTALL.md), [flashing](FLASHING.md), [safety](T1101-SAFETY.md).

## Branch model

| Branch | Purpose |
| --- | --- |
| `master` | Vendor-kernel Omarchy Linux: GKI 5.10.237 + Arch Linux ARM/Omarchy. |
| `mainline` | Separate Linux 7.3.3 port. Does not replace master; not booting on hardware yet. |

The two branches share a repository but not a kernel. Do not copy mainline
patches into master or vice versa.

## End-to-end boot chain (master)

```text
Boot ROM / preloader
  -> LK (Morpheus multiboot)
  -> boot_a: Android boot v4 image built by boot/mkboot.sh linux
       kernel Image.gz has an embedded initramfs (CONFIG_INITRAMFS_SOURCE)
       Android ramdisk is intentionally empty
  -> kernel starts /linuxinit (rdinit=/linuxinit, compiled into the kernel)
       stage0: mounts proc/sys/dev, logs to kmsg, loads vendor modules
       looks for PARTNAME=init_boot_b; if it is a raw newc cpio, unpacks to
       /stage1 and execs /stage1/init
       otherwise falls back to the built-in /omarchy/libexec/init-main
  -> init-main / stage1:
       starts USB debug link as early as possible
       finds and mounts PARTNAME=userdata (ext4, label omarchy-root)
       switch_root /newroot /sbin/init
  -> systemd/Omarchy on the Arch Linux ARM rootfs
```

Key consequence: the Linux boot image has **no Android ramdisk**. The vendor
ramdisk (from `vendor_boot`/Android boot) is still overlaid by Android's boot
flow, so all project-owned files live under `/omarchy`; Android owns `/bin`,
`/etc`, `/init`, `/system`, `/lib` in that combined ramdisk.

## Kernel implementation

Primary files:

- `kernel/build.sh` — the complete kernel pipeline, with subcommands
  `fetch config build verify dist` (default runs all).
- `kernel/stock.config` — stock GKI-derived config baseline.
- `kernel/omarchy-t1101.config` — T1101/Omarchy overrides.
- `kernel/abi-exceptions.txt`, `kernel/abicmp.py`, `kernel/check-oracle.py`,
  `kernel/symbollist.py` — ABI verification against the stock/vendor symbols.
- `kernel/oracle/` — recorded vendor module/symbol data used as ABI oracle.
- `kernel/manifest_14119954.xml` — Android CI build manifest provenance.
- `kernel/ABI-NOTES.md` — detailed ABI/compat rules.

Pipeline:

1. Fetch pinned AOSP common kernel commit
   `f82f7360927ec011a4510c0e503d1aafd6d10df9` (Android 12 GKI 5.10.237) and
   clang `r416183b` into `work/kernel/`.
2. Apply the stock config/overrides. KASAN, full LTO and CFI stay enabled to
   preserve the vendor module ABI. Debug info is disabled to fit build limits.
3. `CONFIG_INITRAMFS_SOURCE` points at `work/initramfs/out/initramfs-builtin.cpio`
   (uncompressed newc built by `initramfs/build-initramfs.py`).
4. `CONFIG_CMDLINE` carries the stock T1101 command line plus
   `rdinit=/linuxinit`; the Linux boot image command line is empty.
5. Build `Image`, compress with `gzip -9 -n`, compute checksums, and compare
   exported symbol CRCs against the vendor oracle.
6. `boot/mkboot.sh linux` wraps `Image.gz` as Android boot header v4
   (OS 12.0.0, patch 2025-09, empty command line/ramdisk) and enforces the
   64 MiB `boot_a` limit.

The kernel does **not** use mainline panel/touch/audio drivers; the vendor
modules are loaded from the Android vendor ramdisk and the rootfs. That is why
master can support hardware that mainline cannot yet.

## Initramfs implementation

Primary files:

- `initramfs/build-initramfs.py` — generates the cpio archives without root.
- `initramfs/initramfs-src/linuxinit` — stage0 `/linuxinit`.
- `initramfs/initramfs-src/init-main` — full built-in init and the stage1
  payload (`/stage1/init`).
- `initramfs/initramfs-src/bin/usb-gadget` — NCM/ECM configfs gadget,
  static `172.16.42.1/24` tablet side, host `172.16.42.2`.
- `initramfs/initramfs-src/bin/rescue-shell`, `continue-boot`,
  `initramfs-src/src/reboot-bootloader.c` — rescue/recovery helpers.
- `initramfs/fetch-alpine.sh`, `initramfs/tools/apkfetch.py` — pinned Alpine
  busybox/busybox-extras/musl fetch.
- `initramfs/build-reboot-bootloader.sh` — static aarch64 helper.

Generated artifacts under `work/initramfs/out/`:

- `initramfs-builtin.cpio` — embedded in the kernel (`/linuxinit` plus
  `/omarchy`).
- `initramfs.cpio.gz` / `initramfs-builtin.cpio.gz`.
- `stage1.cpio` — raw uncompressed newc for `init_boot_b`, hard limit 8 MiB.
- `stage1-rescue.cpio`, `stage1-diag.cpio` — rescue/diagnostic variants.

Stage0 behavior (`linuxinit`):

1. Mount proc/sys/devtmpfs, log `omarchy-stage0: alive` to kmsg.
2. Arm an unconditional 60 s timer that warm-reboots to the bootloader if
   stage1 does not take over.
3. Load modules from the stock vendor ramdisk `modules.load` in dependency
   order, logging each `insmod`.
4. Find `init_boot_b`; if it starts with newc magic `070701`, unpack to
   `/stage1` and exec `/stage1/init`.
5. Otherwise exec the built-in `/omarchy/libexec/init-main`.
6. Never exit PID 1; all failures park in a sleep loop and the timer can
   recover to fastboot.

`init-main` behavior:

1. Make an idempotent early userspace: proc/sys/dev/devpts/configfs/tmpfs,
   never block on `/dev/console`; everything goes to kmsg/pstore.
2. Start the USB gadget as soon as possible; supervise telnetd/fallback nc.
3. Wait for `PARTNAME=userdata` (or label `omarchy-root`), mount ext4.
4. Move `/dev /proc /sys` into `/newroot`, `switch_root` to `/sbin/init`.
5. Failure paths keep PID 1 alive and offer rescue; autologs to kmsg/pstore.
6. Optional `AUTOREBOOT_SECS`/`no-autoreboot` control warm reboot into
   bootloader when no USB host/root appears.

Rescue USB: tablet `172.16.42.1`, host `172.16.42.2`, NCM/ECM; initramfs telnet
port 23 via `rescue-shell`, rootfs SSH on port 22. Security expectations and
password handling are documented in `docs/T1101-SAFETY.md` and
`docs/INSTALL.md`; do not copy credentials into new docs.

## Rootfs implementation

Primary files:

- `rootfs/build-rootfs.sh` — build Arch Linux ARM + Omarchy tree/images.
- `rootfs/fetch-alarm.sh`, `rootfs/configure-rootfs.sh`,
  `rootfs/deploy-onboard.sh`, `rootfs/make-rootfs-image.sh`,
  `rootfs/edit-rootfs.sh` — download, configure, deploy, image, and inspect.
- `rootfs/overlay/` — systemd units, SSH/sudoers, journald, network, grow-root,
  USB gadget service, host-key service, zram tweaks.
- `rootfs/onboard/` — hardware bring-up and userspace helpers: module load
  lists, `mount-vendor.sh`, audio UCM, keyboard/OSK, touch boost, OTG mode,
  battery/power helpers, GPU/browser/video experiments.
- `rootfs/audio/`, `rootfs/video/`, `rootfs/onboard/video/` — speaker UCM and
  V4L2/video helper components.
- `omarchy/` — Omarchy-staged Lua/QML/systemd/files for the tablet desktop.
- `graphics/`, `connectivity/`, `power/` — GPU/panvk/browser-trial tooling,
  Wi-Fi/BT bridge binaries, battery/USB current helpers.
- `archive/` — historical iPlay experiments, kept for reference only.

Rootfs build properties:

- Arch Linux ARM 2026.08 base tarball; packages and Omarchy installed inside a
  qemu-user/binfmt chroot.
- ext4 root image, label `omarchy-root`, grown on first boot to fill
  `userdata`; sparse image output for flashing.
- Build refuses to overwrite an existing `work/rootfs/tree`; use
  `rootfs/edit-rootfs.sh` for inspection instead.
- Outputs: `work/rootfs/out/omarchy-t1101-rootfs.sparse.img`,
  `omarchy-t1101-rootfs.ext4`, `IMAGE-METADATA.txt`, `SHA256SUMS`.
- First boot defaults and required password changes are in `docs/INSTALL.md`.

## CI workflows

- `.github/workflows/kernel.yml` — manual GKI 5.10.237 build; caches kernel
  source/toolchain/CI artifacts; builds initramfs; verifies ABI/vendor symbol
  oracle; builds `boot-linux.img`; uploads kernel/initramfs artifacts.
- `.github/workflows/rootfs.yml` — manual rootfs build; restores pinned
  compilers/archives; builds connectivity helpers and fgd; builds ext4/sparse
  rootfs; verifies image metadata/packages; uploads transfer artifacts.
- `.github/workflows/helpers.yml` — offline power-helper tests and static
  `fgd-kernel-mode` build.
- `.github/workflows/mainline.yml` exists only to build the mainline branch
  kernel; it is not part of master's Omarchy build.

## Tools and entry points

| File | Purpose |
| --- | --- |
| `boot/fetch-mkbootimg.sh` | Fetch pinned AOSP mkbootimg/unpack_bootimg with SHA-256. |
| `boot/mkboot.sh` | Build boot v4 Linux image (no flashing). |
| `boot/preflight-and-backup.sh` | Capture live partition state before writes. |
| `boot/backup-partitions.sh` | Partition backup helper. |
| `boot/unpack-firmware.sh` | Unpack stock boot/vendor images into work. |
| `boot/lpdump.py`, `boot/mega_info.py` | Partition/device inspection. |
| `kernel/build.sh` | Full GKI build/verify/dist pipeline. |
| `initramfs/build-initramfs.py` | Generate embedded/stage1 cpio. |
| `rootfs/build-rootfs.sh` | Build Arch/Omarchy rootfs images. |
| `connectivity/prepare-build.sh`, `connectivity/build.sh` | Static Wi-Fi/BT helpers. |
| `power/src/build-fgd.sh` | Static fuel-gauge daemon. |

## Observability and recovery

- No serial console: kmsg/ramoops/pstore are primary eyes; stage0/init log heavily.
- Initramfs rescue telnet and rootfs SSH share the USB NCM link
  `172.16.42.1`.
- `boot/preflight-and-backup.sh` stores live partition state before any write.
- The retained stock ROM zip and `boot.img` hash are in
  `HANDOFF-T1101-MASTER.md`.
- Never flash partitions outside the documented master write scope.

## Known limitations

See `docs/WORKING-STATE.md` for the authoritative user-facing status and
`README.md` for the feature matrix. Do not infer mainline status from master:
the mainline branch currently fails before userspace on T1101.
