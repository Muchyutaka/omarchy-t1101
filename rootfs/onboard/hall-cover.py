#!/usr/bin/python
"""
TECNO T1101 hall smart-cover watcher.

Adapted from the hallcoverfix Magisk module's service.sh.
Watches the hall_1 evdev device and toggles Hyprland DPMS
when the cover is opened/closed.

Uses a simple approach: watches for key events from hall_1
and toggles the display on/off. No need to know specific scancodes.
"""
import os
import select
import struct
import subprocess
import time
from pathlib import Path

EV_KEY = 1
EVENT_FMT = "<llHhh"
EVENT_SIZE = struct.calcsize(EVENT_FMT)

HALL_DEV = None


def find_hall_device():
    """Find the /dev/input/eventN device for hall_1."""
    blocks = Path("/proc/bus/input/devices").read_text().split("\n\n")
    for block in blocks:
        if "hall_1" not in block:
            continue
        for line in block.splitlines():
            if line.startswith("H: Handlers="):
                for token in line.split():
                    if token.startswith("event"):
                        return f"/dev/input/{token}"
    return None


def dpms_toggle():
    """Toggle DPMS: if display is off, turn on; if on, turn off."""
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
    run_dir = Path(env["XDG_RUNTIME_DIR"]) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env.setdefault("HYPRLAND_INSTANCE_SIGNATURE", sigs[-1])

    # First check current state
    try:
        result = subprocess.run(
            ["hyprctl", "monitor", "-1"],
            env=env, capture_output=True, text=True, timeout=5
        )
        # If DPMS is off, we'll turn it on, and vice versa
        # Use a simple approach: dispatch dpms enable/disable based on current
        # Actually, let's just toggle via a timer
        code = (
            'hl.timer(function() '
            'hl.dispatch(hl.dsp.dpms({ action = "toggle" }) '
            'end, { timeout = 150, type = "oneshot" })'
        )
        subprocess.run(["hyprctl", "eval", code], env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    except Exception:
        pass


def dpms_off():
    """Turn display off via Hyprland DPMS."""
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
    run_dir = Path(env["XDG_RUNTIME_DIR"]) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env.setdefault("HYPRLAND_INSTANCE_SIGNATURE", sigs[-1])
    code = (
        'hl.timer(function() '
        'hl.dispatch(hl.dsp.dpms({ action = "disable" })) '
        'end, { timeout = 150, type = "oneshot" })'
    )
    subprocess.run(["hyprctl", "eval", code], env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def dpms_on():
    """Turn display on via Hyprland DPMS."""
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
    run_dir = Path(env["XDG_RUNTIME_DIR"]) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env.setdefault("HYPRLAND_INSTANCE_SIGNATURE", sigs[-1])
    code = (
        'hl.timer(function() '
        'hl.dispatch(hl.dsp.dpms({ action = "enable" })) '
        'end, { timeout = 150, type = "oneshot" })'
    )
    subprocess.run(["hyprctl", "eval", code], env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def main():
    global HALL_DEV
    HALL_DEV = find_hall_device()
    if not HALL_DEV:
        print("hall_1 device not found, retrying in 5s...")
        time.sleep(5)
        main()
        return

    fd = os.open(HALL_DEV, os.O_RDONLY | os.O_NONBLOCK)
    print(f"Watching hall_1 at {HALL_DEV}")

    try:
        while True:
            if not select.select([fd], [], [], 1.0)[0]:
                continue
            try:
                data = os.read(fd, EVENT_SIZE * 32)
            except OSError:
                continue
            for off in range(0, len(data) - EVENT_SIZE + 1, EVENT_SIZE):
                _, _, typ, code, val = struct.unpack_from(EVENT_FMT, data, off)
                if typ != EV_KEY or val != 1:
                    continue
                # Any key press from hall_1 toggles the display
                print(f"hall key event: code={code:#x} val={val} -> toggling DPMS")
                dpms_toggle()
    finally:
        os.close(fd)


if __name__ == "__main__":
    main()
