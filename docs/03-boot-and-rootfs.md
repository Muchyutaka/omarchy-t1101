# T1101 boot chain and root filesystem

**Status: validated on the TECNO T1101 (2026-12-22).** This page describes the boot chain used by the current install. For flashing and rollback, use [FLASHING.md](FLASHING.md) and [T1101-SAFETY.md](T1101-SAFETY.md). Older iPlay/GKI 5.10.149 notes do not apply here.

## Boot chain

1. The kernel's embedded stage0 starts at `/linuxinit`, mounts the early filesystems, and loads the stock T1101 vendor ramdisk's `modules.load` closure.
2. Stage0 searches for shared `init_boot_b` and runs the stage1 raw newc cpio if present. The built-in init is the fallback.
3. Stage1 creates the USB rescue/debug gadget, locates Main's userdata partition by `PARTNAME=userdata`, mounts the ext4 root, and `switch_root`s to systemd.
4. The rootfs runs Arch Linux ARM with Omarchy 4.6.2. `omarchy-hw.service` mounts Main's vendor EROFS/vendor_dlkm extents read-only, loads the audited T1101 module subsets, and attempts the MediaTek connectivity helpers.
5. A first-boot systemd unit grows the ext4 filesystem to the userdata partition's full size.

The current install boots through this chain with `init_boot_b` left zeroed; stage0 falls back to the built-in full init when no stage1 is present. The original stock `boot.img` is the rollback source.

## Build

- Kernel and initramfs: `.github/workflows/kernel.yml`.
- Omarchy rootfs and static connectivity helpers: `.github/workflows/rootfs.yml`.
- Rootfs uses the verified Arch Linux ARM aarch64 bootstrap archive, official Omarchy stable packages pinned to 4.6.2, and an ext4 image with `orphan_file` and `metadata_csum_seed` disabled for GKI 5.10 compatibility.
- The rootfs image is built at 16 GiB and expands online to the userdata partition at first boot.

New artifacts still need a successful workflow run, verified SHA-256 manifest, and checked image metadata before flashing. Deployment commands are in [FLASHING.md](FLASHING.md).

## Vendor partition handling

`rootfs/onboard/mount-vendor.sh` reads the LP metadata from Main's `super` partition at runtime and mounts the single extents for `vendor_a` (erofs) and `vendor_dlkm_a` (ext4, mounted `noload`) read-only through a loop device with `--sizelimit`. No offsets are hard-coded; an OTA that moves the extents is followed automatically, and a missing or multi-extent partition makes the mount fail with a clear error (multi-extent layouts would need `dmsetup`). Linux never writes any `super` partition.

### Vendor module subsets

Stage0 loads the stock vendor ramdisk's `modules.load` closure, which already contains the display stack (`mediatek-drm.ko`, `mediatek-drm-gateic.ko`, `mtk_disp_notify.ko`, panel/DSI helpers) and core connectivity/audio dependencies. `rootfs/onboard/load-*.list` then loads the T1101 subsets needed after `switch_root`: GPU (`mali_kbase_mt6789.ko`, `ged.ko`, GPU frequency/QoS), audio/codec, touch, sensors, power/thermal, zram, and the non-Wi-Fi MediaTek connectivity chain. `wmt_chrdev_wifi.ko` and `wlan_drv_gen4m_6789.ko` are deliberately loaded only after the `mtk-wmt-init` loader stage by `wifi-up.sh`.

The remaining vendor_dlkm modules are intentionally **not** loaded: camera/ISP, secure display/video (Trusty/Widevine), hardware video codec and JPEG, debug/perf/tracing helpers, and modem/GPS tethering functions. They are not needed for a basic desktop, and loading Trusty/secure or camera stacks without T1101-specific validation would add risk. Hardware video decode is therefore not claimed; Chromium uses software decode until those paths are audited on-device.

## Recovery gate

Run `boot/preflight-and-backup.sh` with ROM 2 active first, keep a second copy off-device, and verify live fastboot names/sizes/slot state. The reviewed procedure and rollback command are in [FLASHING.md](FLASHING.md). Morpheus LK and all other shared partitions remain untouched.
