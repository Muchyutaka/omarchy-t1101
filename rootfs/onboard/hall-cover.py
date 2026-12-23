#!/usr/bin/python
"""
TECNO T1101 hall smart-cover watcher - v3 (fixed val handling).

Watches /dev/input/event5 (hall_1) for cover open/close events.
- code=0xFC → cover closed events (val=0 or val=1) → screen OFF
- code=0xFD → cover open events (val=0 or val=1) → screen ON

Fixed to handle both val=0 (key release) and val=1 (key press),
matching the actual live event data from the T1101 device.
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

COVER_CLOSED = 0xFC
COVER_OPEN = 0xFD

# State tracking
stable_state = "closed"  # start assuming cover closed
last_stable_time = 0
debounce_ms = 200  # require events to be stable for this long


def dpms_off():
    """Force display off via Hyprland DPMS."""
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
    run_dir = Path(env["XDG_RUNTIME_DIR"]) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env.setdefault("HYPRLAND_INSTANCE_SIGNATURE", sigs[-1])
    code = 'hl.dispatch(hl.dsp.dpms({ action = "disable" }))'
    subprocess.run(["hyprctl", "eval", code], env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def dpms_on():
    """Force display on via Hyprland DPMS."""
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
    run_dir = Path(env["XDG_RUNTIME_DIR"]) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env.setdefault("HYPRLAND_INSTANCE_SIGNATURE", sigs[-1])
    code = 'hl.dispatch(hl.dsp.dpms({ action = "enable" }))'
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


def should_act(code, val):
    """Check if this event should trigger cover state change."""
    # Act on cover closed (0xFC) or cover open (0xFD) codes,
    # regardless of val (0=release, 1=press)
    if code == COVER_CLOSED:
        return True  # any val for cover closed
    if code == COVER_OPEN:
        return True  # any val for cover open
    return False


def main():
    global stable_state, last_stable_time

    dev = find_hall_device()
    if not dev:
        print("hall_1 device not found, keeping display OFF")
        dpms_off()
        return

    # Start with display OFF (cover closed assumption)
    print(f"hall-cover: display OFF on startup at {dev}")
    dpms_off()

    fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
    print(f"watching {dev} for cover events (0xFC=closed, 0xFD=open)")

    try:
        while True:
            if not select.select([fd], [], [], 0.5)[0]:
                # Check if enough time has passed to stabilize state
                now = time.monotonic()
                if now - last_stable_time > 0.5 and stable_state == "open":
                    # Cover has been open steadily for 500ms → turn display ON
                    print("cover stable: OPEN → turning display ON")
                    dpms_on()
                    last_stable_time = now
                elif now - last_stable_time > 0.5 and stable_state == "closed":
                    # Cover has been closed steadily for 500ms → turn display OFF
                    print("cover stable: CLOSED → keeping display OFF")
                    dpms_off()
                    last_stable_time = now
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

                if typ != EV_KEY:
                    continue

                # Check if this is a cover event (0xFC or 0xFD),
                # regardless of val (0=release, 1=press)
                if not should_act(code, val):
                    continue

                now = time.monotonic()

                if code == COVER_CLOSED:
                    stable_state = "closed"
                    # Debounce: only act after stable period
                    if now - last_stable_time > debounce_ms / 1000:
                        print(f"cover closed (0xFC) → display OFF")
                        dpms_off()
                        last_stable_time = now

                elif code == COVER_OPEN:
                    stable_state = "open"
                    if now - last_stable_time > debounce_ms / 1000:
                        print(f"cover open (0xFD) → display ON")
                        dpms_on()
                        last_stable_time = now


except OSError:
    print(f"hall-cover: device error, keeping display OFF")
    dpms_off()
finally:
    try:
        os.close(fd)
    except OSError:
        pass
    # Ensure display is OFF when script exits
    dpms_off()


if __name__ == "__main__":
    main()