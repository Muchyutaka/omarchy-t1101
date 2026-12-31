# Master power, charger and battery implementation

Branch: `master` (vendor-kernel Omarchy).

## Status

Charger/fuel-gauge support uses the vendor kernel modules and the T1101 PMIC
gauge. Battery, USB current and power helpers are documented in
`docs/WORKING-STATE.md`. This is the vendor path, not the mainline charger/gauge
port.

## Stack

```text
vendor charger/gauge modules (from Android vendor partitions)
  -> MT6366 PMIC fuel gauge / charger driver
  -> power_supply/upower
  -> fgd-kernel-mode helper + Omarchy status UI
  -> battery/UBS-current diagnostics
```

## Files

| Path | Purpose |
| --- | --- |
| `rootfs/onboard/load-power.list` | Power/charger/gauge modules loaded after rootfs boot. |
| `power/src/fgd-kernel-mode.c` | Static aarch64 fuel-gauge daemon helper. |
| `power/src/build-fgd.sh` | Cross-build for `fgd-kernel-mode`. |
| `power/systemd/fgd-kernel-mode.service` | Runs the helper. |
| `power/systemd/omarchy-usb-host-current.service` | USB host-current control service. |
| `power/staged/omarchy-sleep-disabled.conf` | Sleep policy for the tablet. |
| `power/tools/` | Battery-cycle report, battery log, power status, USB current. |
| `power/tests/` | Offline fake-kernel tests for the helpers. |
| `rootfs/overlay/etc/systemd/system/omarchy-tablet-*.service` | Rootfs power/tablet services. |

## Build/test

```sh
sh power/tests/run-fgd-tests.sh                    # offline protocol tests
OUT=$PWD/power/out CC=aarch64-linux-gnu-gcc sh power/src/build-fgd.sh
```

`.github/workflows/helpers.yml` builds and tests the static helper.

## Debugging

- `power/tools/tablet-power-status.py`, `tablet-battery-log.py`,
  `battery-cycle-report.py` on the tablet.
- Check `dmesg` for charger/gauge and `upower -d`/sysfs `power_supply`.
- USB host current is exposed through `power/tools/usb-host-current.py` and the
  corresponding systemd service.

## Limitations

- Sleep/suspend behavior is intentionally constrained; see
  `power/staged/omarchy-sleep-disabled.conf` and `docs/WORKING-STATE.md`.
- The helper depends on the vendor kernel power_supply ABI.
- Mainline charger/gauge is deferred; T1101 uses SC8950 in the vendor DT.
