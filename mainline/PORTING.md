# T1101 mainline porting log

## Current status

**Built, not booted.** GitHub Actions run `51928821629` (commit `cac0cf6`,
workflow `.github/workflows/mainline.yml`, target `boot`) produced:

- `work/mainline/artifact/t1101-mainline-boot/boot-mainline.img`
  (`aee22593b8a26bafeb3bd1f7853bb528bd4b033be85bdebec9d3dd5ac7fea1cc`)
- `Image.gz` (`62303fe5e7f84fe900bfcce414fca0809f21adadbaaae5f5d0ff147e6f613fd9`)
- `mt6789-t1101.dtb` (`49492e690a4ab9117fd68fbd0ab3c298370b1b4b2ec843fe95b2aad88646dfd9`)
- `config` (`7f8b02f59bd4925d715a2dfd76d1c73260d0eec28b0f677a8d2de294cbb42cf5`)

Verified statically: Android boot v4 header, 14.5 MiB kernel, embedded
initramfs (`rdinit=/t1101-init`), embedded DTB with `void,dtb = "t1101-m1"`,
8 GiB `/memory@40000000`, T1101 ramoops (`0x48090000`, `0xe0000`), dynamic
`ssmr-reserved-cma_memory`, UFS/MUSB/MT6366/watchdog/pstore built in.
Nothing has been flashed or booted. Patches `0025`, `0029`, `0031` were skipped:
they modify code introduced by Q25-only patch `0024` (battery temp / PMIC
thermal / DSI handoff, not milestone 1).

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

- Milestone 1 explicit disables: display pipeline (`dsi0` + itel FT8057S
  placeholder panel, `disp_pwm0`, `mutex`, `mipi_tx0`, `ovl0`, `rdma0`),
  touch (`spi0`), audio (`afe_sound`, `sound`, itel foursemi amp), charger
  (`sgm41542`), haptic (`aw8622x`), NFC (`pn544`), keypad, `mmc1`, `consys`/
  `wifi`.
- T1101 nodes still missing drivers/timing: `icnl9951r` panel and DSI timing,
  Jadard touch, four Awinic `aw87xxx` amps, SC8950 charger, T1101 fuel-gauge
  profile, CONNSYS.
- T1101 live DT does not capture `/memory` or full `/reserved-memory`; 8 GiB at
  `0x40000000` and non-ramoops/no-map carveouts are from the 8 GiB reference
  map and marked TODO in the DTS. Confirm against `/proc/iomem` and
  `/sys/firmware/devicetree` after first boot.
- `dtbs_check` has not been run.

## Required work before a flash test

1. [x] Build the kernel + DTS in CI or on a suitable host.
2. [x] Verify the embedded T1101 DTB is the one mainline uses (static check of
   `Image.gz`/DTB; runtime check still needed).
3. Confirm UFS, pwrap/MT6366, clocks, pinctrl, USB MUSB and USB gadget config.
4. Prove pstore/ramoops survives a crash and reboot on the current kernel.
5. Prove a recovery path: `fastboot boot`, or a tested BROM/preloader route.
6. Test the mainline image with `fastboot boot` first; do not write `boot_a`.
7. Only after USB SSH works, prepare the `boot_a` flash.

## Flash readiness checklist

- [x] Mainline kernel builds cleanly.
- [ ] `dtbs_check` passes for the T1101 DTS.
- [ ] Embedded DTB marker visible in `/proc/device-tree`.
- [ ] Rootfs mounts read-write and systemd reaches multi-user.
- [ ] USB NCM enumerates and SSH is reachable.
- [ ] pstore has a mainline boot log.
- [ ] Recovery path tested and documented.
- [x] `m2_boot.img` checksum verified.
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
