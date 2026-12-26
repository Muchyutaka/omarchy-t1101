# Mainline port plan

Ordered to keep the vendor-kernel image bootable while each step is developed.
No step is allowed to write a partition until its rollback is tested.

## 0. Preserve the working image

- Keep `master` and the existing vendor-kernel image untouched.
- Record the current `boot_a` image, rootfs image, and LK/recovery state.
- Mainline experiments use a separate boot image and a separately named output;
  never `fastboot -w`, never write `m2_*`/`r2_*`, `super`, LK, or shared
  partitions.

## 1. Reuse the MT6789 SoC series

Start from the Q25 `patches/mt6789-soc/0001-0023` series (derived from
`mtk_g99-mainline`) and the relevant 7.3 hardware fixes. Carry only generic SoC
changes; keep Q25 board patches out of the T1101 tree.

A closer board-level reference is `sysretq0/advan-x1-android-mainline`:
AOSP `android-mainline` 7.3.0, MT6789, Chipone SPI0 touch, RT1711H USB-C,
MT6366 audio, and a full staged patch series. Use it as the primary DTS/build
base; use Q25 for the extra MT6789 SoC/board-fix ideas. Advan is a phone, so
do not copy its display/charger/audio wiring unchanged.

Deliverable: a patch queue that applies cleanly to Linux 7.3.3 and builds
`Image.gz` + DTBs for `mt6789`.

## 2. Write the T1101 board DTS

Copy the structure of `mt8781-zinwa-q25.dts` and `mt6789-itel-s666ln.dts`, then
replace the board layer using the T1101 vendor DT:

- memory/reserved-memory layout;
- PMIC/regulators and I2C buses;
- DSI panel + backlight + 90 Hz timing;
- Goodix touch and hall/accelerometer;
- MT6366 audio + Awinic amplifiers;
- SC8989x charger + gauge;
- MT6631 CONNSYS;
- USB/MUSB and Type-C.

Deliverable: `mainline/dts/mt6789-t1101.dts` that compiles and exposes the
minimum console/USB/display path.

## 3. Boot with embedded DTB

Follow the Q25/itel approach: link the T1101 DTB into the kernel image and
substitute it for LK's vendor DTB in `head.S`. This avoids depending on the
vendor 5.10 DT while keeping the stock LK.

Deliverable: a `boot_a` image that reaches a serial/USB console.

## 4. Display and GPU

Bring up `mediatek-drm`, DSI, the panel, and Panfrost. The T1101 vendor kernel
already proves the panel/backlight wiring; mainline needs the correct panel
driver, DSI timing, and CMA placement.

Deliverable: framebuffer/DRM output and a DRM render node; Panfrost GLES test.

## 5. Input, audio, power

- Touch, hall, accelerometer, keys.
- MT6366 audio + Awinic amplifier path; use the vendor UCM as the routing
  reference.
- SC8989x charger, gauge, USB role switching.

Deliverable: usable tablet, not just a console.

## 6. Connectivity and remaining blocks

- MT6631 Wi-Fi/BT (out-of-tree CONNSYS modules).
- USB host/device switching.
- Camera/suspend/video decode are later, matching the vendor-kernel open items.

## Validation gates

Each stage needs a documented rollback and a `boot_a`-only flash path. Do not
touch `userdata` for kernel experiments. Keep a known-good boot image and a
known-good `master` build available at all times.
