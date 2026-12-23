#!/usr/bin/python
"""
TECNO T1101 hall smart-cover watcher - minimal.

Forces display OFF on startup (fixes: cover closed but display still on).
Toggles display ON/OFF on any hall_1 key event.

No need to know specific scancodes - works with whatever the T1101 generates.
Adapted from the hallcoverfix Magisk module approach.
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

HALL_DEV = "/dev/input/event5"

# Track display state
display_on = False


def dpms_set(state):
    """Set display state explicitly."""
    global display_on
    display_on = state
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
    run_dir = Path(env["XDG_RUNTIME_DIR"]) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env.setdefault("HYPRLAND_INSTANCE_SIGNATURE", sigs[-1])
    action = "enable" if state else "disable"
    code = 'hl.dispatch(hl.dsp.dpms({{ action = "' + action + '" }}))'
    subprocess.run(["hyprctl", "eval", code], env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def dpms_toggle():
    """Toggle display state."""
    global display_on
    display_on = not display_on
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
    run_dir = Path(env["XDG_RUNTIME_DIR"]) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env.setdefault("HYPRLAND_INSTANCE_SIGNATURE", sigs[-1])
    code = 'hl.dispatch(hl.dsp.dpms({ action = "toggle" }))'
    subprocess.run(["hyprctl", "eval", code], env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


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


def main():
    global display_on

    dev = find_hall_device()
    if not dev:
        print("hall_1 device not found, forcing display OFF")
        dpms_set(False)
        return

    # Start with display OFF (cover closed assumption)
    print(f"hall-cover: display OFF on startup at {dev}")
    dpms_set(False)

    # Open device and watch for key events to toggle
    try:
        fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
        print(f"watching {dev} for hall key events")

        while True:
            if not select.select([fd], [], [], 1.0)[0]:
                continue
            try:
                data = os.read(fd, EVENT_SIZE * 32)
            except OSError:
                continue

            for off in range(0, len(data) - EVENT_SIZE + 1, EVENT_SIZE):
                try:
                    _, _, typ, code, val = struct.unpack_from(EVENT_FMT, data, off)
                except struct.error:
                    continue

                # Any key press from hall_1 toggles display
                if typ == EV_KEY and val == 1:
                    print(f"hall key -> toggling display")
                    dpms_toggle()

    except OSError:
        print(f"could not open {dev}, display stays OFF")
        dpms_set(False)
    finally:
        try:
            os.close(fd)
        except OSError:
            pass
        # Ensure display is OFF when script exits
        dpms_set(False)


if __name__ == "__main__":
    main()