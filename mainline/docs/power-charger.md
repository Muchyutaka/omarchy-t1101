# Mainline power, charger and battery (deferred)

Status: charger/gauge/power management are not enabled for milestone 1. The
tablet may not charge correctly under mainline; do not rely on it.

## Hardware from the live/vendor DT

- Charger: `southchip,sc8950` at `i2c@11017000` (`i2c6`), address `0x6b`,
  IRQ GPIO4.
- Charger OTG regulator: `usb-otg-vbus`, range `0x4a0150..0x50df20 µV`.
- PMIC MUIC/charger: `mt6375@34` present but `status = "disabled"` in the vendor
  DT.
- Fuel gauge: `soc/pwrap@10026000/mt6366/mtk_gauge`; T1101 battery profiles in
  the vendor DT.
- USB-C PD: Richtek TCPC `usb_type_c@4e`, IRQ GPIO69.
- Battery: 8000 mAh design capacity in the board DTS (T1101 value).

## Current board DTS

- the itel `sgm41542` charger node is disabled; the T1101 `sc8950` node is not
  yet ported/enabled.
- the itel battery/gauge node is disabled (`TODO: OCV table for this cell` in
  the DTS).
- No mainline SC8950/gauge driver is enabled.
- Charging is therefore **not** validated in milestone 1.

## Next phase

1. Port the SC8950 charger driver (register map/binding) and enable the node at
   `i2c6@0x6b`, IRQ GPIO4.
2. Port/verify the MT6366 fuel gauge and T1101 battery profile; do not reuse
   itel OCV tables blindly.
3. Add thermal/battery safety limits before allowing charging.
4. Keep the device on a known-good charger/vendor boot for battery-critical
   work.

Reference: `mainline/vendor-dt.md` (charger/gauge section), vendor DT battery
profiles, and master `power/` helpers.
