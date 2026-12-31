# Mainline subsystem documentation

This directory contains the implementation manuals for the **`mainline`**
branch (Linux 7.3.3 port). Read `HANDOFF-T1101-MAINLINE.md` and
`mainline/IMPLEMENTATION.md` first for status and the cross-cutting layout.

Current status: **not booting on T1101 hardware yet**. CI and QEMU build/boot
the kernel/initramfs; on the tablet `fastboot boot` falls back to the vendor
`5.10.237-android12` slot before userspace. No partition has been flashed.

| Document | Covers |
| --- | --- |
| [boot-chain.md](boot-chain.md) | LK, fastboot, embedded DTB, initramfs, current fallback |
| [devicetree.md](devicetree.md) | T1101 DTS, memory/reserved map, core nodes, disabled nodes |
| [kernel-build.md](kernel-build.md) | Patch series, config, build targets, artifacts |
| [usb.md](usb.md) | MUSB, PHYs, TCPC, NCM/ACM, rescue shell |
| [storage.md](storage.md) | UFS config, userdata rootfs detection/mount |
| [audio.md](audio.md) | Deferred audio: MT6366 codec + T1101 amps |
| [graphics.md](graphics.md) | Deferred display pipeline, panel, GPU, framebuffer debug |
| [touch.md](touch.md) | Deferred Jadard SPI touch |
| [power-charger.md](power-charger.md) | Deferred SC8950 charger, gauge, battery |
| [connectivity.md](connectivity.md) | Deferred CONNSYS/Wi-Fi/BT |
| [debugging-qemu.md](debugging-qemu.md) | Test matrix, QEMU proof, framebuffer markers, pstore |
| [recovery-safety.md](recovery-safety.md) | Stock ROM, no-flash rule, rollback constraints |

Do not infer master/vendor behavior from these docs. The working
vendor-kernel system is on the `master` branch.
