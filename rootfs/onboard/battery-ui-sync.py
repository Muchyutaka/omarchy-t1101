#!/usr/bin/python3
"""Correct a stale T1101 UI SOC after the GM3.0 gauge initialises.

The kernel gauge starts its UI percentage from the PMIC RTC value. After a
gauge hand-off that RTC value can be the 50% sentinel, while the coulomb
counter already knows the real SOC (for example 66%). Only raise the UI value
when it is clearly behind the coulomb counter; never lower it, so a boot cannot
make the reported runtime suddenly collapse.
"""
import pathlib
import sys
import time

BATTERY = pathlib.Path("/sys/class/power_supply/battery")
GAUGE = pathlib.Path(
    "/sys/devices/platform/soc/10026000.pwrap/10026000.pwrap:mt6366/"
    "mt6358-gauge/power_supply/mtk-gauge"
)


def read_int(path):
    try:
        return int(path.read_text().strip())
    except (OSError, ValueError):
        return None


def main():
    raw = ui = None
    for _ in range(15):
        raw = read_int(GAUGE / "info_con0_soc")
        ui = read_int(GAUGE / "rtc_ui_soc")
        capacity = read_int(BATTERY / "capacity")
        if raw is not None and ui is not None and capacity is not None and capacity >= 0:
            break
        time.sleep(1)
    else:
        print("battery-ui-sync: gauge values not ready", file=sys.stderr)
        return 0

    if not (1 <= raw <= 100 and 1 <= ui <= 100):
        print(f"battery-ui-sync: ignoring raw={raw} ui={ui}", file=sys.stderr)
        return 0
    if raw <= ui + 10:
        print(f"battery-ui-sync: keeping raw={raw} ui={ui}")
        return 0

    try:
        (GAUGE / "rtc_ui_soc").write_text(f"{raw}\n")
        (BATTERY / "uisoc").write_text(f"{raw * 100}\n")
    except OSError as error:
        print(f"battery-ui-sync: could not update UI SOC: {error}", file=sys.stderr)
        return 1
    print(f"battery-ui-sync: corrected stale UI SOC {ui} -> {raw}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
