# T1101 vendor devicetree inventory

Extracted from the live stock DT (`/sys/firmware/devicetree/base`) on the
tablet, not from a guessed reference board. Use these values when writing
`mt6789-t1101.dts`.

## Display and touch

| Item | Value |
| --- | --- |
| DSI | `dsi@14013000`, compatible `mediatek,dsi0`, `mediatek,mt6789-dsi` |
| Panel A | `panel1@0`, `jd9366ts,fhd,dsi,vdo,dj,hjc,90hz,x1101`, `reg = 0` |
| Panel B | `panel2@0`, `icnl9951r,fhd,dsi,vdo,hjr,hkc,90hz,x1101`, `reg = 1` |
| Selected panel marker | `chosen/touch,lcm_name = icnl9951r_fhd_dsi_vdo_hjr_hkc_90hz_x1101_lcm_drv` |
| Panel reset | GPIO85 (`reset-gpios`) |
| Panel `tpreset` | GPIO152 |
| Panel bias | GPIO55 and GPIO54 |
| Backlight | `soc/mtk_leds/backlight`, label `lcd-backlight`, max 255, LED mode 4 |
| Touch | `soc/spi0@1100a000/touch@0`, Jadard `jadard,jdcommon` + `adaptive-touchscreen` |
| Touch SPI | SPI0, CS0, max 8 MHz (`0x7a1200`) |
| Touch IRQ | GPIO9 |
| Touch reset | GPIO152 |
| Touch resolution | x=1199 (`0x4af`), y=1919 (`0x77f`) |
| Touch reports | panel coords 1200×1920, 32×50 sense, cascade supported |

The live tree exposes both panels; the T1101 90 Hz panel should use the
`icnl9951r` driver. Confirm at runtime before finalizing panel timing.

## Audio

Four Awinic `aw87xxx_pa` nodes:

| Bus | Address | dev_index | reset GPIO |
| --- | --- | --- | --- |
| `i2c@11f00000` | `0x58` | 2 | GPIO59 |
| `i2c@11f00000` | `0x5b` | 3 | GPIO61 |
| `i2c@11eb1000` | `0x58` | 0 | GPIO60 |
| `i2c@11eb1000` | `0x5b` | 1 | GPIO? |

The PMIC side is `mt6358codec`, `mt6789-mt6366-sound`, and `accdet`. The
vendor-kernel UCM on `master` is the routing reference.

## Charger, gauge, USB-C

| Item | Value |
| --- | --- |
| Charger | `southchip,sc8950` at `i2c@11017000`, address `0x6b` |
| Charger IRQ | GPIO4 |
| Charger OTG regulator | `usb-otg-vbus`, 0x4a0150–0x50df20 µV |
| PMIC MUIC/charger | `mt6375@34` is present but `status = disabled` |
| Fuel gauge | `soc/pwrap@10026000/mt6366/mtk_gauge` |
| USB-C PD | `usb_type_c@4e` on `i2c@11e00000` (Richtek TCPC), IRQ GPIO69 |
| USB-C role | `role_def = 5`, vconn supply enabled |
| USB data | MUSB controller; vendor uses the SC8989x/OTG regulator path |

## GPU and PMIC

| Item | Value |
| --- | --- |
| GPU | `mali@13000000`, `mediatek,mali`, `arm,mali-valhall` |
| GPU IRQs | GPU/MMU/JOB/EVENT/PWR (5 interrupts) |
| PMIC | `mt6366` at `pwrap@10026000` |
| Regulators | MT6358 regulator tree, including `buck_vgpu`, `buck_vcore`, `buck_vproc11/12` |
| Codec | `mt6358codec` |
| RTC/ADC | `mt6358rtc`, `mt635x-auxadc` |

## Connectivity

| Item | Value |
| --- | --- |
| Wi-Fi/BT | MediaTek MT6631 CONNSYS, vendor modules in `vendor_dlkm` |
| Modem | MT6789 ECCCI/DPMAIF; later phase |
| USB | MUSB + Richtek TCPC at `usb_type_c@4e` |

## What is still missing

- Panel DSI timing and init sequence (vendor panel modules).
- Touch Jadard protocol/IRQ flags and pinctrl state.
- Full Awinic amplifier wiring and supplies.
- Full reserved-memory map and LK handoff values.
- MT6631 EMI address/firmware paths for the T1101 board.

These must be copied from the vendor DT into a real `mt6789-t1101.dts` before
any mainline build is considered bootable.
