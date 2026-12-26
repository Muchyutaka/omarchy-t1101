# Licensing

Original work in this repository (documentation, scripts, configuration, and source files
without their own license header) is released under the MIT License in [LICENSE](LICENSE).
Some of it, for example `connectivity/src/mtk-bt-bridge.c` and `sensors/tablet-orientation`,
uses interface details (ioctl numbers, packet layouts) learned from MediaTek's GPL kernel
sources.

Exceptions, which keep the license of the code they derive from:

| Files | License | Why |
|---|---|---|
| `connectivity/src/mtk-wmt-init.c` | GPL-2.0 | Marked in the file: ioctl numbers derived from MediaTek's GPL kernel headers |
| `power/src/fgd-kernel-mode.c` | GPL-2.0-only | Protocol structures derived from the GPL vendor gauge driver |
| `mainline/reference/q25/patches/*` | GPL-2.0 | Imported MT6789/Q25 mainline patch series from the Zinwa Q25 tree, retained with SPDX headers and attribution |
| `mainline/dts/mt6789.dtsi`, `mainline/dts/mt6789-t1101.dts` | GPL-2.0-or-later | MT6789 SoC base from the Advan X1 android-mainline tree and the T1101 board draft |
| `kernel/omarchy-t1101.config`, `kernel/stock.config` | GPL-2.0 | Linux kernel configuration |
| `rootfs/upower/upower-v1.91.5.tar.bz2`, `rootfs/upower/upower-t1101.patch`, `rootfs/upower/build-upower-tablet.sh`, `rootfs/prebuilt/upowerd-patched` | GPL-2.0-or-later | UPower 1.91.5 source, T1101 patch and the patched `upowerd` binary built from it |
| `archive/iplay/touch-ui/wvkbd/tablet-wvkbd-v0.20.patch`, `archive/iplay/touch-ui/tests/keyboard-test.c` | GPL-3.0 | Patch against / tests linking [wvkbd](https://github.com/jjsullivan5196/wvkbd) |
| `graphics/panvk/patches/*.patch`, `graphics/browser-gpu/*.patch` | MIT | Patches against Mesa |
| `graphics/historical/patches/*.patch` | BSD-3-Clause | Patch against Hyprland |
| `omarchy/staged/prepare-runtime.py` | MIT | Embeds and patches snippets of Omarchy's QML |
| `archive/iplay/shell-plugin/design/omarchy-touch-review.html` | Icons ISC (Lucide, license inline) | Embedded icon set |
| `archive/iplay/video/hw-format/m21s-convert.c` | MIT | Header in file |

No third-party source trees, vendor binaries or firmware are included apart from the
pinned UPower 1.91.5 source tarball (GPL-2.0-or-later) and its patch and patched binary in
`rootfs/upower/` and `rootfs/prebuilt/upowerd-patched`. Build scripts download upstream
sources at pinned commits, each under its own license (Linux and busybox GPL-2.0,
Mesa MIT, Hyprland BSD-3-Clause, wvkbd GPL-3.0, mkbootimg Apache-2.0, musl MIT). Vendor files
(MediaTek/Alldocube) are copied by each user from their own device and are not
redistributed here.

Product names (Alldocube, MediaTek, Helio, Mali, Omarchy, Chromium, YouTube) belong to their
owners; this project is not affiliated with them.
