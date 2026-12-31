# T1101 mainline handoff — read this first

Last updated: 2026-12-31. This file is the context handoff for a fresh session
with no prior conversation. The local checkout under `~/t1101linux` is being
deleted except for the stock ROM zip; this document and the GitHub branches are
the durable state. This file lives on `mainline`; `master` has its own
`HANDOFF-T1101-MASTER.md`.
Implementation details: `mainline/IMPLEMENTATION.md`.

## Repository and branches

- Repo: `Muchyutaka/omarchy-t1101` (`origin`).
- `mainline`: Linux 7.3.3 mainline port for TECNO MegaPad 11 (T1101, MT6789 /
  MT8781). All active work is here.
- `master`: existing vendor-kernel / Omarchy Linux work. Do not overwrite the
  vendor-kernel work; this handoff is about `mainline`.
- Mainline base: itel RS4 `hanxthvy/itel-rs4-linux`, Linux 7.3.3, commit
  `89db53fbb9a9fd518bc84b550d39c3dc272567cc`.
- MT6789 SoC patch series: `mainline/reference/q25/patches/mt6789-soc/`.
  Build applies `0001`..`0023` plus generic fixes
  `0025 0026 0027 0029 0030 0031 0033 0034 0035`.
  `0024`, `0028`, `0032` are Q25-board-only and skipped. `0025`, `0029`, `0031`
  currently fail to apply because they need `0024` context; the build script
  skips them cleanly (battery temp / PMIC thermal / DSI handoff fixes).
- Kernel config: `mainline/reference/q25/config/config-mt6789-mainline-7.3.aarch64`.
- DTS: `mainline/dts/mt6789-t1101.dts` + `mainline/dts/mt6789.dtsi`.
- Build script: `mainline/scripts/build-t1101.sh`.
- CI: `.github/workflows/mainline.yml`, runs on push to `mainline` and manual
  dispatch; artifacts uploaded under `t1101-mainline-<target>`.
- Latest debug build (framebuffer markers, see below): GitHub Actions run
  `51965920247`, commit `1dc6af9`, success. Artifact
  `boot-mainline.img` SHA-256
  `75cc85fa46349df85edabbbfc7d598c144a8897215eccb9c4ed6baf510742466`.
  Earlier verified builds are documented below.

## Current status: milestone 1 does NOT boot on the tablet yet

Proven:

- CI builds Linux 7.3.3 (`7.3.3-t1101`) with the embedded `mt6789-t1101.dtb`
  and embedded initramfs.
- QEMU boots that exact kernel/embedded-DTB/initramfs to `/t1101-init`.
  Therefore the `head.S` embedded-DTB handoff and initramfs are structurally
  valid.
- `fastboot boot` itself works on the tablet: a **vendor Omarchy kernel**
  repacked with only its version string changed booted and reported
  `5.10.237-android12-9-90014-...`.

Not working:

- Mainline via `fastboot boot` always disappears/reboots back into the vendor
  `5.10.237-android12-9-00014` Omarchy/Hyprland slot. It never reaches
  initramfs, never exposes USB NCM, and never writes pstore/pmsg logs.
- No partition has been flashed during this debugging. Only `fastboot boot`
  (RAM-only) was used. `fastboot flash` has NOT been used.
- A successful milestone 1 must eventually show:
  `uname -r` = `7.3.3-t1101`, and
  `/proc/device-tree/chosen/void,dtb` = `t1101-m1`.

## Hardware evidence from the live vendor Linux boot

Captured while the tablet ran vendor Omarchy Linux, not Android:

- SoC: MT8781/MT6789, 8 CPUs: 6× cortex-a55 (reg 0x0,0x100..0x500) and
  2× cortex-a76 (reg 0x600,0x700). PSCI `arm,psci-1.0`, method `smc`.
- `/memory` is `0x40000000` size `0x200000000` (8 GiB). `/proc/iomem` confirms
  System RAM up to `0x23fffffff`. `MemTotal` ≈ 7.44 GiB after reserves.
  `mem=7G` and `mem=6G` tests still failed.
- Arch timer on live DT uses level-high PPIs. Mainline DTS was changed to
  level-high (commit `d6a2150`).
- Live reserved-memory includes:
  - ramoops/pstore `0x48090000` size `0xe0000`
    (record/console/pmsg sizes from stock cmdline: `0x1000/0x40000/0x40000`)
  - `ssmr-reserved-cma_memory`: dynamic shared DMA pool, live size
    `0x26000000` (608 MiB), alignment `0x1000000` (the vendor_boot DTB's
    0x10000000 was stale; LK patches it at boot)
  - framebuffer `0xfe41a000` size `0x1bdd000`
  - `tkv-reserved 0xffff7000` size `0x8000`,
    `tran_devmsg 0x7ffaf000`,
    TEE `0x70000000` size `0x6000000`,
    TEE secure `0x7de00000`,
    GZ `0x7ec00000` size `0x1200000`,
    GZ log `0x7e600000`, unmap `0x7e800000`, MCUPM `0x7fea0000`,
    and the other modem/SSPM/SCP entries.
  The DTS was updated to the live map in commit `fbc3eed`.
- Live framebuffer/panel hints: `atag,videolfb-vramSize=0x1be0000`,
  `atag,videolfb-lcmname=nt36672e_fhdp...`; touch resolution is 1200×1920.
  The debug framebuffer markers assume 1200×1920, stride 4800, 32 bpp,
  physical base `0xfe41a000`.
- Display/touch/audio/charger/gauge/Wi-Fi stay disabled for milestone 1.
- `ssmr-reserved-cma_memory` really is dynamic; do not put its `reg` back.

## Test history (important — do not repeat blindly)

| Test | Result |
| --- | --- |
| Vendor kernel repacked with version `90014`, `fastboot boot` | Works; proves fastboot boot path |
| Initial mainline CI image (`aee225...`) | Vendor fallback |
| Initramfs mount-dir fix (`046f...`) | Vendor fallback |
| Corrected live reserved-memory (`6f55...`) | Vendor fallback |
| Artifact3 + timer IRQ level-high | Vendor fallback |
| Rescue initramfs + pmsg (`cb1f...`) | Vendor fallback; no pmsg file |
| `console=tty0` only without `console=ttyGS0` | Vendor fallback |
| No `console=` at all | Vendor fallback |
| `mem=7G`, `mem=6G` | Vendor fallback |
| `nosmp` with `clk_ignore_unused`/`pd_ignore_unused` preserved | Vendor fallback |
| `nosmp` image that accidentally dropped clk/pd flags | White screen/hang (test bug; not meaningful) |
| Disabled GPU/CMDQ/cpufreq-hw via compatible-string patch | Vendor fallback |

Other observations:

- `/sys/fs/pstore` after fallback is empty. `systemd-pstore` is disabled on the
  vendor rootfs, and `/var/lib/systemd/pstore` is empty. The rescue build wrote
  to `/dev/pmsg0`, but no pmsg record appeared after reboot.
- The white screen means mainline did not reset immediately; it hung before
  initramfs. It is not the vendor Omarchy display.
- Vendor `/proc/iomem` kernel code is `0x40000000..0x4248ffff`, so LK loads the
  Image at `0x40000000`. Embedded DTB sits inside the kernel image (around
  `0x4154e000`); QEMU proves this addressing is fine.

## What is in the mainline tree now

- `mainline/dts/mt6789-t1101.dts`: milestone-1 T1101 DTS. It disables display
  pipeline, touch, audio, charger, haptic, NFC, keypad, MMC1, CONNSYS/Wi-Fi;
  enables UFS, USB2/MUSB/u2phy, UART0, pwrap/MT6366, watchdog, pstore, etc.
- `mainline/initramfs/t1101-init`: mounts `/proc,/sys,/dev`, waits for
  `userdata` (`PARTNAME=userdata`, fallback `blkid -L omarchy-root`), mounts
  ext4, moves mounts, `switch_root /newroot /sbin/init`. If mount fails it
  creates a USB NCM rescue gadget at `172.16.42.1/24` with
  `nc -lk -p 2323 -e busybox sh` and an infinite PID1 wait. It also logs to
  `/dev/kmsg` and `/dev/pmsg0`.
- `mainline/patches/0001-arm64-embed-mt6789-t1101-dtb-in-head.S.patch`:
  embeds the built DTB in `arch/arm64/kernel/head.S` and returns the embedded
  FDT from `arch/arm64/kernel/pi/map_kernel.c`.
- `mainline/patches/0002-t1101-fb-boot-markers.patch`: **temporary debug patch**
  (commit `1dc6af9`). Writes colored bars to the framebuffer at
  `0xfe41a000`, stride 4800, width 1200:
  - row 0 red: kernel entry before MMU (`head.S`)
  - 64 green: after `setup_arch`
  - 96 blue: after `init_IRQ`
  - 128 yellow: after `console_init`
  - 160 magenta: after `smp_prepare_cpus`
  - 192 cyan: after early initcalls
  - 224 white: after `smp_init`
  - 256 orange: before `do_basic_setup` (driver initcalls)
  - 288 purple: after `do_basic_setup`
  - 320 pink: after `wait_for_initramfs`
  To remove the debug instrumentation later, delete the `0002-*.patch` file and
  the loop that applies `0002` in `build-t1101.sh` (or `git revert 1dc6af9`).
- `build-t1101.sh` targets:
  - `dtbs`: apply patches, sync DTS, build `mediatek/mt6789-t1101.dtb`.
  - `image`: build initramfs + `Image.gz` with embedded DTB.
  - `boot`: `image` plus Android boot v4 `boot-mainline.img` via pinned
    mkbootimg.
  - Env overrides: `WORK`, `KSRC`, `TARBALL`, `PATCHES`, `CONFIG`, `OUT`,
    `INITRAMFS_SRC`, `JOBS`, `KR`, `CROSS`.
  - Toolchain selection: `CROSS`, then `aarch64-linux-gnu-`, then
    clang/LLD (`LLVM=1 LLVM_IAS=1`).
- CI installs `gcc-aarch64-linux-gnu`, fetches verified mkbootimg, runs
  `mainline/scripts/build-t1101.sh boot`, uploads `work/mainline/out/`.
  GitHub artifact retention is 30 days; rebuilding is cheap-ish (~30 min).

## How to build from scratch

```sh
git clone https://github.com/Muchyutaka/omarchy-t1101.git
cd omarchy-t1101
git checkout mainline
# either push a commit to mainline and let GitHub Actions build, or:
mainline/scripts/build-t1101.sh boot
```

Build artifact appears in `work/mainline/out/`:
`boot-mainline.img`, `Image.gz`, `mt6789-t1101.dtb`, `config`, `SHA256SUMS`.
The kernel tree is extracted under `work/mainline/linux-7.3.3`; delete
`work/` freely after copying artifacts.

## QEMU verification (offline proof the image is valid)

Docker was used because the host had no `qemu-system-aarch64`. A persistent
container can be created with:

```sh
docker run -d --name qemu-keep -v /tmp/opencode/qemu:/work debian:bookworm sleep infinity
docker exec qemu-keep bash -c 'apt-get update -qq && apt-get install -y -qq --no-install-recommends qemu-system-arm'
```

QEMU needs a `virt` DTB with `psci { method = "hvc"; }`, GICv3
(`-M virt,gic-version=3`), PL011 UART, and a `ramoops` reserved node if testing
pstore. The T1101 DTB embedded in the Image was replaced in a copy of the raw
Image with a QEMU DTB of ≤ original size (the embedded DTB is 56,379 bytes;
`mt6789-t1101.dtb` after `fbc3eed`). The QEMU boot reached:

```text
Run /t1101-init as init process
t1101-m1: init alive, kernel 7.3.3-t1101, cmdline ...
```

This proves `head.S`/`map_kernel.c`/initramfs are not the cause of the tablet
failure. Do not interpret QEMU success as hardware success.

## Current hypothesis / next work

The failure is a **very early T1101 hardware-specific boot hang** before
postcore initcalls (before ramoops/pstore). Ruled out: image format, embedded
DTB handoff, initramfs, console arguments, memory size 7/6 GiB, SMP-only,
GPU/CMDQ/cpufreq drivers. Not yet tested: the new framebuffer markers.

Next steps, in order:

1. Boot the latest debug artifact (run `51965920247`, SHA
   `75cc85fa...`) via `fastboot boot` and report which colored bars appear.
   No flashing.
2. If red appears but green does not: hang in `head.S`/`setup_arch`/
   early memory/GIC/PSCI. Compare live T1101 DT early nodes vs our DTS.
3. If green/yellow appear but later bars do not: hang at the indicated stage;
   focus there.
4. If no red appears: framebuffer base/stride or panel scanout assumption is
   wrong. Next best is a real UART/earlycon, or use a simple-framebuffer node
   and fbcon; neither has been done yet.
5. If initramfs is reached, USB NCM rescue/SSH or pmsg should expose logs. If
   only rootfs mount fails, debug UFS separately.
6. Do not flash `boot_a` until mainline boots via `fastboot boot` and a tested
   rollback exists. The old local preflight/m2_boot backups are being deleted
   with `work/`; the kept stock ROM zip can recreate a stock `boot.img`, but it
   is **not** the current vendor Omarchy Linux boot image. Verify recovery path
   before any write.

## Stock ROM / recovery

Kept at the workspace root (do not commit; it is large):

```text
/home/yutaka/t1101linux/Tecno-MegaPad-11-T1101-27.zip
size 6.3 GiB
sha256 b6036b918296e308d842110c3aaf0df414cd628b172084079c66826209852c2b
```

It contains `boot.img` (Android boot v4, 67,108,864 bytes, kernel
19,659,735 bytes, ramdisk 1,380,093 bytes, SHA-256
`cd5014801188c3cf846fa643b8939abdb82053920d9c9fa05caa0fb25c0267ef`).
Extract only that member with:

```sh
unzip -p Tecno-MegaPad-11-T1101-27.zip boot.img > boot.img
```

`boot.img` from the stock ROM is a stock Android/TECNO image, not the Omarchy
Linux vendor boot currently on `boot_a`. Do not assume it is a drop-in rollback
for the Linux installation.

## Safety rules

- Never flash, wipe, or modify any tablet partition without explicit user
  approval. `fastboot boot` only loads into RAM and is preferred for tests.
- Never write `super`, `vendor_boot*`, `dtbo*`, `vbmeta*`, `lk`, preloader,
  `nvram`, `nvdata`, `persist`, `metadata`, `misc`, or `m2_*`/`r2_*`.
- If a flash is ever approved, first record live partition names/sizes and
  verify a rollback image on the host. Do not rely on deleted `work/` backups.
- The tablet's USB debug link is `172.16.42.1` (tablet), host `.2`;
  vendor rootfs SSH credentials are in the `master` documentation; do not
  publish private keys, serials or credentials here.
