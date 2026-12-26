# T1101 mainline porting log

## Current status

**Not ready to flash.** There is a draft board DTS and an imported SoC DTS
base, but no mainline kernel image has been built or booted on the tablet.

Base decisions:

- Primary kernel/board base: `hanxthvy/itel-rs4-linux`, Linux 7.3.3, commit
  `89db53fbb9a9fd518bc84b550d39c3dc272567cc`.
- Hardware data: T1101 stock `vendor_boot` DTB and `dtbo.img`, plus the live
  `/sys/firmware/devicetree/base` tree.
- T1101 DTS: `mainline/dts/mt6789-t1101.dts`.
- SoC DTS: `mainline/dts/mt6789.dtsi` (itel 7.3.3 base).
- The stock ROM contains compiled vendor modules only; they cannot be loaded
  into mainline. Driver behavior must be ported from source references.

## First milestone

A mainline kernel that:

1. boots with the T1101 DTB,
2. mounts the existing ALARM `userdata` rootfs,
3. exposes USB NCM and accepts SSH,
4. does not need display, touch, audio or Wi-Fi yet.

## Build prerequisites

- x86_64 Linux build host or GitHub Actions.
- Linux 7.3.3 source with the itel/Q25 MT6789 SoC patches.
- `aarch64-linux-gnu-gcc` or AOSP clang.
- `dtc`, `bc`, `bison`, `flex`, `cpio`, `make`, `perl`, `python3`.
- The T1101 DTS copied into
  `arch/arm64/boot/dts/mediatek/mt6789-t1101.dts`.
- The DTB linked into the kernel image and substituted in
  `arch/arm64/kernel/head.S`.

## Current draft limitations

- Display node still carries the itel panel/timing, not `icnl9951r`.
- Touch is still the itel FocalTech node, not Jadard.
- Audio is still the itel FS1599 route, not four Awinic `aw87xxx` amps.
- Charger/gauge values are mostly itel; SC8950 and T1101 battery calibration
  are not verified.
- Memory/reserved-memory is still the itel map until checked against the T1101
  live DT.
- No mainline kernel image or boot image exists yet.

## Required work before a flash test

1. Build the kernel + DTS in CI or on a suitable host.
2. Verify the embedded T1101 DTB is the one mainline uses.
3. Confirm UFS, pwrap/MT6366, clocks, pinctrl, USB MUSB and USB gadget config.
4. Prove pstore/ramoops survives a crash and reboot on the current kernel.
5. Prove a recovery path: `fastboot boot`, or a tested BROM/preloader route.
6. Test the mainline image with `fastboot boot` first; do not write `boot_a`.
7. Only after USB SSH works, prepare the `boot_a` flash.

## Flash readiness checklist

- [ ] Mainline kernel builds cleanly.
- [ ] `dtbs_check` passes for the T1101 DTS.
- [ ] Embedded DTB marker visible in `/proc/device-tree`.
- [ ] Rootfs mounts read-write and systemd reaches multi-user.
- [ ] USB NCM enumerates and SSH is reachable.
- [ ] pstore has a mainline boot log.
- [ ] Recovery path tested and documented.
- [ ] `m2_boot.img` checksum verified.
- [ ] Main active, slot `a`, boot partition size/checksum checked.
- [ ] Explicit approval before any partition write.

## Flash command once approved

Show the exact command and rollback first; do not run this yet:

```sh
fastboot flash boot_a boot-mainline.img
```

Rollback:

```sh
fastboot flash boot_a /path/to/preflight-main/m2_boot.img
```

Never write `super`, `vendor_boot`, `dtbo`, `vbmeta*`, `lk`, preloader,
`nvram`, `nvdata`, `persist`, `metadata`, `misc`, `m2_*` or `r2_*`.
