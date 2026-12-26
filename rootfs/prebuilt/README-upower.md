# Patched upowerd for T1101

`upowerd-patched` is `/usr/lib/upowerd` built from pinned UPower 1.91.5
(`upower-v1.91.5.tar.bz2`, SHA-256 `c465a1c7fc05d00ac2bc7321c19b9b7e479410d8392bd7eb3e714275729629fd`)
with `rootfs/upower/upower-t1101.patch` applied on the tablet.

Why: the T1101's vendor battery supply reports `status=Charging` with
`current_now=0` when the SouthChip charger has terminated (`charger/status=Full`),
so stock UPower shows a charging icon indefinitely and `time to full` of 36 h.
The patch cross-checks `/sys/class/power_supply/charger/status` and reports
`fully-charged` (`battery-full-charged-symbolic`). It also corrects the 10× too
small `charge_full_design` (0.8 Ah reported vs 8 Ah actual) by scaling the
design capacity, so UPower's design energy and battery health stay meaningful
as the battery ages. It also honors the `UPowerIgnore` udev property, so the
vendor's fake `tran-auto-test` battery and always-online `mtk-*` supplies no
longer confuse the battery icon or aggregate state. For the MT6789 gauge it
prefers the live coulomb SOC (`info_con0_soc`) over the kernel UI SOC, which
can stay anchored to a stale RTC value. The vendor gauge also exports no
`voltage_*_design`, which made UPower fall back to `voltage_now` and drift
`energy-full` between 33 and 35 Wh; the patch uses the nominal 3.85 V design
voltage (the gauge OCV profile averages ~3.85 V; `constant_charge_voltage`
4.4 V is the charge ceiling, not nominal) so the battery size is stable at
30.8 Wh (8 Ah × 3.85 V).

Rebuild on the tablet with:
```sh
/opt/omarchy-tablet/build/upower/build-upower-tablet.sh
```
Requires `glib2-devel` (for `gdbus-codegen`), `meson`, `ninja`, `gcc`, `pkgconf`.

Verified on device: plugged in + charging → `charging`; charger `Full` →
`fully-charged` (`battery-full-charged-symbolic`); unplugged → `discharging`,
`energy-full-design = energy-full = 30.8 Wh` (stable across state of charge).
Bogus `tran-auto-test` and `mtk-*` supplies are hidden from UPower by the
`UPowerIgnore` rule. The reported percentage follows the gauge's live coulomb
SOC even when the kernel UI SOC is stale.
