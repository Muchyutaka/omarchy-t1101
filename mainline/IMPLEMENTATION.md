# T1101 mainline implementation

This is the implementation-level reference for the **`mainline`** branch: the
Linux 7.3.3 port for the TECNO MegaPad 11 (T1101, MT6789 / MT8781). The working
vendor-kernel Omarchy installation is `master`; it has its own
`HANDOFF-T1101-MASTER.md` and `docs/IMPLEMENTATION.md`.

Read `HANDOFF-T1101-MAINLINE.md` first for the current status and test history.
This file explains the cross-cutting architecture. Subsystem manuals:

- [Boot chain](docs/boot-chain.md)
- [Devicetree](docs/devicetree.md)
- [Kernel build](docs/kernel-build.md)
- [USB / NCM rescue](docs/usb.md)
- [Storage / UFS](docs/storage.md)
- [Audio](docs/audio.md)
- [Graphics/display/GPU](docs/graphics.md)
- [Touch](docs/touch.md)
- [Power/charger/battery](docs/power-charger.md)
- [CONNSYS/Wi-Fi/BT](docs/connectivity.md)
- [Debugging/QEMU/markers](docs/debugging-qemu.md)
- [Recovery/safety](docs/recovery-safety.md)
- [Docs index](docs/README.md)

## Scope and current result

Milestone 1 target: boot mainline, mount the existing ALARM `userdata` rootfs,
bring up USB NCM + SSH. Display/touch/audio/charger/gauge/Wi-Fi/BT are not
required.

Current result: **not booting on hardware yet.** CI and QEMU prove the kernel,
embedded DTB and initramfs are structurally valid. On the tablet,
`fastboot boot` returns to the vendor `5.10.237-android12` slot before
userspace. No partition has been flashed.

## Branch and source model

- Repo: `Muchyutaka/omarchy-t1101`.
- `mainline`: this branch.
- `master`: vendor-kernel Omarchy Linux, untouched by this port.
- Base: itel RS4 Linux 7.3.3, `hanxthvy/itel-rs4-linux`,
  commit `89db53fbb9a9fd518bc84b550d39c3dc272567cc`.
- Linux source tarball: Linux 7.3.3, extracted by the build script.
- SoC patch reference: `mainline/reference/q25/patches/mt6789-soc/`
  (Zinwa Q25 MT6789 mainline series).
- Board data: T1101 stock `vendor_boot` DTB and live
  `/sys/firmware/devicetree/base`; hardware inventory in
  `mainline/vendor-dt.md`.
- Config: `mainline/reference/q25/config/config-mt6789-mainline-7.3.aarch64`.

## Patch pipeline

`mainline/scripts/build-t1101.sh` applies, in order:

1. Q25 patches `0001`..`0023` for MT6789 clocks, CMDQ, cpufreq, DTS, dvfsrc,
   EMI interconnect, FHCTL, Panfrost, I2C, IOMMU bindings, pwrap, PWM, regulator
   coupler, SMI, TPHY, build fixes, and pinctrl.
2. Generic 7.3 fixes `0025 0026 0027 0029 0030 0031 0033 0034 0035`.
   `0024`, `0028`, `0032` are Q25-board-only and skipped. `0025`, `0029`,
   `0031` need `0024` context; the script skips them cleanly.
3. `mainline/patches/0001-arm64-embed-mt6789-t1101-dtb-in-head.S.patch`:
   - puts the compiled `mt6789-t1101.dtb` in `.rodata` via `.incbin`;
   - sets the FDT pointer (`x21`) to that embedded blob in `head.S`;
   - returns the embedded FDT directly from
     `arch/arm64/kernel/pi/map_kernel.c` when it lies inside the kernel image.
4. `mainline/patches/0002-t1101-fb-boot-markers.patch` (temporary debug):
   - writes colored bars to the framebuffer at `0xfe41a000` (1200×1920,
     stride 4800) at boot stages. Remove this patch/loop when debugging is
     complete. Color map is in the handoff.

The DTB patch is required because T1101's LK DTB does not match mainline
bindings. `/chosen/void,dtb = "t1101-m1"` is the runtime marker proving the
embedded DTB is in use.

## Board DTS implementation

Files:

- `mainline/dts/mt6789-t1101.dts` — T1101 board.
- `mainline/dts/mt6789.dtsi` — itel MT6789 SoC base (synced over the Q25 tree
  by the build script).
- `mainline/dts/README.md` — DTS scope/status.

`/chosen`:

- `void,dtb = "t1101-m1"` — verify at runtime with
  `cat /proc/device-tree/chosen/void,dtb`.
- `bootargs = "console=tty0 console=ttyGS0 loglevel=7 rdinit=/t1101-init ..."`
  with panic/softlockup/hardlockup timeouts and `clk_ignore_unused
  pd_ignore_unused arm64.nomte`.

Memory and reserved memory (live T1101 truth):

- `/memory@40000000`: `0x40000000` size `0x200000000` (8 GiB), confirmed by
  live `/proc/iomem`/`/memory` and vendor boot log. `mem=7G/6G` tests still
  failed.
- `ramoops@48090000`: size `0xe0000`, `record-size=0x1000`,
  `console-size=0x40000`, `pmsg-size=0x40000`; no `ramoops.*` cmdline.
- `ssmr-reserved-cma_memory`: dynamic shared DMA pool, `reusable`, live size
  `0x26000000` (608 MiB), alignment `0x1000000`.
- `framebuffer@fe41a000`: size `0x1bdd000`; debug markers need this region
  mapped, so its `no-map` is removed only while the debug patch is active.
- `tkv-reserved@ffff7000` (32 KiB), `tran_devmsg@7ffaf000`,
  `tee@70000000` (96 MiB), `tee_sec@7de00000`, `gz@7ec00000` (18 MiB),
  `gz_log@7e600000`, `unmap@7e800000`, `mcupm@7fea0000`, plus modem/SSPM/SCP/
  CCI/AP-MD/md_mem/consys/framebuffer/crypto/BL31/AEE entries copied from the
  live vendor map (commit `fbc3eed`).
- `dramc_rk0@13ffff000`, `dramc_rk1@23ffff000`: 8 GiB rank boundaries.
- All entries must stay inside the 8 GiB range; some live entries overlap
  (e.g. dfdmcu and framebuffer) and memblock merges them.

Early/SoC nodes:

- CPUs: 6× cortex-a55 at reg 0,0x100..0x500; 2× cortex-a76 at 0x600,0x700;
  `enable-method = "psci"`; PSCI `arm,psci-1.0`, method `smc`.
- GICv3 at `0x0c000000`/`0x0c040000`, `#interrupt-cells = 4`, PPI partitions
  for cluster0 (A55) and cluster1 (A76).
- Arch timer PPIs high level (matching live DT). Linux timer frequency comes
  from firmware.
- UFS: `ufs@11270000` (`mediatek,mt6789-ufshci`), PHY disabled, `phys`
  deleted, T1101 `vcc-supply = &mt6366_vemc_reg`, UFS clocks and
  `mediatek,ufs-disable-mcq` / `broken-vcc`.
- USB: `usb2@11200000` peripheral/high-speed + `u2phy`, MUSB PHY at
  `11f40000`, USB configfs NCM/ACM built in.
- Enabled core: UART0, pwrap/MT6366 regulators/RTC/ADC, topckgen/infracfg
  clocks, pinctrl, watchdog, ramoops/pstore, ext4, UFS, MUSB, configfs.
- Disabled in board DTS for milestone 1: DSI/panel (`ft8057s` placeholder;
  T1101 live panel is `nt36672e_fhdp...`, not ported), display PWM/mutex/DSI/
  OVL/RDMA, SPI0 + FocalTech touch (T1101 touch is Jadard on SPI0), AFE/
  sound, itel FS2105 amp, SGM41542 charger, AW8622 haptic, PN544 NFC, keypad,
  MMC1, CONNSYS/Wi-Fi. Charger/gauge/audio/display are later phases.
- `rt1711h` USB-C TCPC remains enabled on I2C0 at `0x4e`, IRQ GPIO69; MUSB is
  forced peripheral for the NCM/ACM gadget.

Known DTS TODOs: confirm every reserved address on a live mainline boot; port
the real panel/touch/audio/charger/gauge; only then enable those nodes.

## Build script implementation

`mainline/scripts/build-t1101.sh [dtbs|image|boot]`:

Environment: `WORK`, `KSRC`, `TARBALL`, `PATCHES`, `CONFIG`, `OUT`,
`INITRAMFS_SRC`, `JOBS`, `KR`, `CROSS`, `BUSYBOX_APK`.

Stages:

1. `prepare_tree` — download/extract Linux 7.3.3 if absent; apply Q25 patches
   and local patches once; marker `.t1101-prepared` avoids repeated patching.
2. `sync_board` — copy board DTS and `mt6789.dtsi` into
   `arch/arm64/boot/dts/mediatek/`, add `mt6789-t1101.dtb` to the DTB Makefile,
   ensure the embedded-DTB patch is applied.
3. `prepare_config` — copy Q25 config, set `LOCALVERSION=-t1101`,
   `INITRAMFS_SOURCE=$INITRAMFS_DIR`, disable DEBUG_INFO, enable required
   built-ins (initramfs gzip, UFS, MUSB, NCM/ACM, watchdog, pstore, ext4,
   MTK pwrap/regulator/clk/pinctrl, simple framebuffer placeholder), then
   `olddefconfig`.
4. `prepare_initramfs` — fetch pinned Alpine static busybox
   (`busybox-static-1.37.0-r35.apk`, SHA-256
   `dccb891593802ade9f50584c5f88f1e7f3899e34bb13b4c5d9c56ee37441b0f8`),
   install `/t1101/bin/busybox`, `/t1101-init`, applet symlinks, and mount-point
   directories `/proc /sys /dev /run /newroot /tmp`.
5. `build_dtb` — build `mediatek/mt6789-t1101.dtb`, copy to `OUT`, verify
   `t1101-m1` marker.
6. `build_image` — prepare initramfs/config/DTB, force-rebuild `head.o`/
   `vmlinux`/`Image.gz` because `head.S` `.incbin`s the DTB, verify marker,
   write `Image.gz`, DTB, config, SHA256SUMS.
7. `build_boot` — run pinned `mkbootimg.py`:
   `--header_version 4 --os_version 12.0.0 --os_patch_level 2025-09 --cmdline ''`,
   enforce ≤64 MiB, add `boot-mainline.img` to SHA256SUMS.

Outputs (`work/mainline/out/`): `boot-mainline.img`, `Image.gz`,
`mt6789-t1101.dtb`, `config`, `SHA256SUMS`.

## Initramfs implementation

`mainline/initramfs/t1101-init` (installed as `/t1101-init`; unique path avoids
the vendor ramdisk's `/init`):

1. Mount proc/sys/devtmpfs (fallback tmpfs+mknod). Create devpts, tmpfs /run
   and /tmp, configfs. Create all mount-point dirs first.
2. Log every step to `/dev/kmsg` and `/dev/pmsg0`.
3. Find `PARTNAME=userdata` in `/sys/class/block/*/uevent`, create the block
   node if needed, fallback to `blkid -L omarchy-root`; wait up to 60 s.
4. Mount ext4 rw on `/newroot`, move `/dev /proc /sys`, unmount /run/tmp,
   `exec switch_root /newroot /sbin/init`.
5. On failure, create USB NCM rescue gadget: gadget `t1101`, VID/PID
   `1d6b:0104`, NCM MACs `02:a1:b2:c3:d4:01/.02`, bind first UDC, configure
   `usb0`/NCM netdev to `172.16.42.1/24`, start
   `busybox nc -lk -p 2323 -e busybox sh`, and park PID1 forever. This gives a
   debug shell even when the rootfs/UFS fail.
6. No display is used; no touch; all diagnostics are USB/kmsg/pmsg.

The initramfs deliberately does not configure SSH; rootfs systemd does that
after switch_root. The rescue nc shell is unauthenticated and only for a
trusted USB host.

## CI implementation

`.github/workflows/mainline.yml`:

- Triggers: push to `mainline` (paths-ignore `**.md`) and manual dispatch with
  target `dtbs|image|boot`.
- Installs build tools (`gcc-aarch64-linux-gnu`, bc/bison/flex/openssl/elf,
  cpio/xz, python3).
- `boot/fetch-mkbootimg.sh` fetches pinned AOSP mkbootimg.
- Runs `mainline/scripts/build-t1101.sh "$target"` (default `boot`).
- Prints `work/mainline/out` and SHA256SUMS.
- Uploads `work/mainline/out/` as `t1101-mainline-<target>`, retention 30 days.

Important runs:

| Run | Change | Boot image SHA-256 |
| --- | --- | --- |
| 51928821629 | initial build | aee22593b8a26bafeb3bd1f7853bb528bd4b033be85bdebec9d3dd5ac7fea1cc |
| 51937527962 | initramfs mount dirs | 046ff0a0237c38728d12fbceef515c6bd005df0da3b82fe988b198c50839e944 |
| 51943119234 | live reserved-memory map | 6f55e0c58e082196ae770f2c7ce502d63398d9d5f8a75917ec9947ec20b00648 |
| 51956249683 | rescue shell + timer high | cb1f126ba603c75ab2823669c377cb3af31fa01ff2dd95b0daa0b53541805b9e |
| 51965920247 | framebuffer debug markers | 75cc85fa46349df85edabbbfc7d598c144a8897215eccb9c4ed6baf510742466 |

Artifacts may expire; rebuild from the repo rather than relying on old files.

## QEMU validation implementation

The host had no aarch64 QEMU; Docker was used:

```sh
docker run -d --name qemu-keep -v /tmp/opencode/qemu:/work debian:bookworm sleep infinity
docker exec qemu-keep bash -c \
  'apt-get update -qq && apt-get install -y -qq --no-install-recommends qemu-system-arm'
```

A minimal QEMU `virt` DTB was compiled with the kernel's `dtc`:
2 CPUs, 2 GiB RAM, GICv3, PL011 UART, PSCI `hvc`, `earlycon`, and optional
ramoops node. The embedded T1101 DTB in a copy of the raw `Image` was replaced
with this DTB (same or smaller size; the T1101 DTB is 56,379 bytes). QEMU was
run with:

```sh
qemu-system-aarch64 -M virt,gic-version=3 -cpu max -m 2048 -smp 2 \
  -nographic -net none -kernel Image-qemu -no-reboot
```

The boot reached `/t1101-init` and logged `t1101-m1: init alive, kernel
7.3.3-t1101`. This proves the mainline binary, `head.S` embedded-DTB handoff,
`map_kernel.c` change and initramfs work; it does not prove T1101 hardware
boot. The QEMU DTB must use PSCI `hvc` (TCG does not implement `smc`).

## Debug instrumentation

`0002-t1101-fb-boot-markers.patch` writes rows of colored pixels to
`0xfe41a000`, stride 4800, width 1200, at these stages:

| Row | Color | Milestone |
| --- | --- | --- |
| 0 | red | `head.S` entry, before MMU |
| 64 | green | after `setup_arch` |
| 96 | blue | after `init_IRQ` |
| 128 | yellow | after `console_init` |
| 160 | magenta | after `smp_prepare_cpus` |
| 192 | cyan | after early initcalls |
| 224 | white | after `smp_init` |
| 256 | orange | before `do_basic_setup` |
| 288 | purple | after `do_basic_setup` |
| 320 | pink | after `wait_for_initramfs` |

To remove it later: delete `mainline/patches/0002-*.patch` and its apply loop in
`build-t1101.sh`, and restore `no-map` on the framebuffer reservation if
desired. The patch is diagnostic, not a fix.

## Test matrix / what has been ruled out

See `HANDOFF-T1101-MAINLINE.md` for the full narrative. Summary:

- Vendor kernel marker (version string changed to `90014`) boots through
  `fastboot boot`, proving the fastboot path.
- Mainline initial/initramfs-fixed/reserved-map/timer-high/rescue builds all
  return to vendor before userspace.
- Console `tty0`-only and no-console builds fail.
- `mem=7G` and `mem=6G` fail; memory size is not the cause.
- `nosmp` with clock flags preserved fails; SMP-only is not the cause. The
  white-screen `nosmp` run that dropped clock flags was a bad test.
- Disabling GPU, CMDQ and cpufreq-hw via compatible strings fails.
- `/sys/fs/pstore` is empty and no pmsg record survives; failure is before
  postcore initcalls/ramoops.
- Latest untested debug build is the framebuffer-marker image above.

Likely remaining area: very early T1101 hardware setup before pstore — DT
early nodes, GIC/timer/PSCI, memblock/reserved, or clock/power initialization.
The framebuffer markers are intended to localize it. If they do not appear,
the next fallback is a real UART/earlycon or a simple-framebuffer/fbcon build.

## Stock ROM and recovery

Retained stock ROM (outside the repo; keep after local cleanup):

```text
Tecno-MegaPad-11-T1101-27.zip
size 6.3 GiB
sha256 b6036b918296e308d842110c3aaf0df414cd628b172084079c66826209852c2b
```

`boot.img` member: Android boot v4, 67,108,864 bytes, kernel 19,659,735,
ramdisk 1,380,093, SHA-256
`cd5014801188c3cf846fa643b8939abdb82053920d9c9fa05caa0fb25c0267ef`.
This is stock Android/TECNO, not the current vendor Omarchy Linux `boot_a`;
verify recovery compatibility before any write. Old local preflight/m2_boot
backups were deleted with `work/`.

## Safety rules

- No flashing/partition writes without explicit user approval.
- `fastboot boot` is RAM-only and is the preferred test path.
- Never write `super`, `vendor_boot*`, `dtbo*`, `vbmeta*`, `lk`, preloader,
  modem/TEE/NVRAM/NVDATA, persist, misc, `m2_*`/`r2_*`, or inactive slots.
- First milestone success is `uname -r` = `7.3.3-t1101` and
  `/proc/device-tree/chosen/void,dtb` = `t1101-m1`; do not flash before this.
