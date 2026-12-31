# Mainline boot chain

## Target chain

```text
Boot ROM / preloader
  -> LK (stock, Morpheus multiboot)
  -> fastboot boot boot-mainline.img (RAM-only) or later boot_a
  -> Android boot v4 header -> Image.gz
  -> arm64 head.S replaces LK's FDT pointer with embedded mt6789-t1101.dtb
  -> mainline kernel, embedded initramfs, /t1101-init
  -> mount userdata rootfs -> switch_root -> systemd -> USB NCM/SSH
```

Display/touch/audio are not required for milestone 1.

## DTB handoff

- `mainline/patches/0001-arm64-embed-mt6789-t1101-dtb-in-head.S.patch`:
  - `.incbin`s `arch/arm64/boot/dts/mediatek/mt6789-t1101.dtb` into `.rodata`;
  - changes `x21` in `preserve_boot_args` to point at the embedded DTB;
  - makes `arch/arm64/kernel/pi/map_kernel.c` return the embedded FDT directly
    when it lies inside the kernel image.
- Runtime marker: `/chosen/void,dtb = "t1101-m1"`.
- `head.o`/`vmlinux` must be rebuilt after changing the DTB; the build script
  force-removes them.

## Initramfs

`mainline/initramfs/t1101-init` is installed at `/t1101-init` (unique path;
vendor ramdisks may own `/init`). It mounts proc/sys/dev, waits for the UFS
`userdata` partition, mounts ext4, moves `/dev /proc /sys`, and `switch_root`s
to `/sbin/init`. If rootfs mount fails it starts a USB NCM rescue shell at
`172.16.42.1:2323` and parks PID 1 forever. It logs to `/dev/kmsg` and
`/dev/pmsg0`.

## Current failure

`fastboot boot` is proven to work (a vendor kernel with a changed version
string booted as `5.10.237-...-90014`). Mainline disappears/falls back before
initramfs, USB or pstore. The vendor `5.10.237-android12-9-00014` slot is then
booted by LK. This is not a partition write.

The embedded-DTB/initramfs implementation is proven in QEMU, so the failure is
early T1101-specific hardware/DTB setup. See `debugging-qemu.md`.
