# Board devicetree

`mt6789-t1101.dts` is the **milestone 1** mainline board DTS based on the itel
RS4 S666LN tree, with T1101 model/battery/memory/ramoops values applied and
unported peripherals disabled. It compiles to
`mt6789-t1101.dtb` and is embedded in the kernel via
`patches/0001-arm64-embed-mt6789-t1101-dtb-in-head.S.patch`; selected
peripherals boot later. `mt6789.dtsi` is the corresponding itel GPL-2.0 SoC
base.

Starting points:

- `refs/itel-rs4-linux/devicetree/mt6789-itel-s666ln.dts`
- `refs/itel-rs4-linux/devicetree/mt6789.dtsi`
- `refs/advan-x1-android-mainline/dts/mt6789-advan-x1.dts`
- `refs/zinwa-q25-linux/devicetree/mt8781-zinwa-q25.dts`

Milestone 1 board state:

- RT1711H on I2C0 at `0x4e`, IRQ GPIO69 (USB-C role detection)
- memory: 8 GiB at `0x40000000` (TODO: confirm live `/memory`)
- ramoops: `0x48090000`, size `0xe0000` (verified from T1101 live cmdline)
- `ssmr-reserved-cma_memory`: dynamic 256 MiB reusable pool (T1101 vendor DTB)
- display/touch/audio/charger/haptic/NFC/keypad/MMC1/CONNSYS nodes disabled

Still TODO after milestone 1:

- panel driver and real DSI timing for `icnl9951r`
- Jadard touch driver/protocol
- Awinic amplifier driver and T1101 audio routing
- SC8989x/SC8950 charger driver
- PMIC fuel gauge / T1101 battery profile
- T1101 pinmux groups, reserved-memory and LK handoff verification
- MT6631 CONNSYS

Do not copy the Q25 or Advan board layer blindly; keep their SoC plumbing and
replace the board nodes with the T1101 values in `../vendor-dt.md`.

