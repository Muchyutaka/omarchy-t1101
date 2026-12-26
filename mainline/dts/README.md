# Board devicetree

`mt6789-t1101.dts` is a **draft** mainline board DTS based on the Advan X1
android-mainline tree, with T1101 values from the stock live DT. It is not
expected to boot yet. `mt6789.dtsi` is the corresponding GPL-2.0 SoC base.

Starting points:

- `refs/advan-x1-android-mainline/dts/mt6789-advan-x1.dts`
- `refs/advan-x1-android-mainline/dts/mt6789.dtsi`
- `refs/zinwa-q25-linux/devicetree/mt8781-zinwa-q25.dts`
- `refs/itel-rs4-linux/devicetree/mt6789-itel-s666ln.dts`

The draft currently changes:

- model/compatible to `tecno,t1101`
- battery to 8000 mAh
- RT1711H on I2C0 at `0x4e`, IRQ GPIO69
- charger on I2C5 at `0x6b`, IRQ GPIO4
- Jadard touch on SPI0, 8 MHz, reset GPIO152, IRQ GPIO9
- `icnl9951r` panel with T1101 reset/bias GPIOs
- four Awinic `aw87xxx_pa` amplifiers on I2C4/I2C7

Still TODO before this can boot:

- panel driver and real DSI timing for `icnl9951r`
- Jadard touch driver/protocol
- Awinic amplifier driver and T1101 audio routing
- SC8989x/SC8950 charger driver
- PMIC fuel gauge / T1101 battery profile
- T1101 pinmux groups, reserved-memory and LK handoff verification
- MT6631 CONNSYS

Do not copy the Q25 or Advan board layer blindly; keep their SoC plumbing and
replace the board nodes with the T1101 values in `../vendor-dt.md`.

