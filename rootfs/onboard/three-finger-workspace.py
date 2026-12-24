#!/usr/bin/python
"""
TECNO T1101 three-finger horizontal swipe -> workspace switch.

The T1101 touchscreen (mtk-tpd) reports MT slots with ABS_MT_POSITION_X/Y and
ABS_MT_BLAST_WIDTH (57) as the per-slot active marker (-1 = lifted), plus
BTN_TOUCH for the gesture. The event number is not stable across boots, so the
device is located by its evdev name in /proc/bus/input/devices.

This watcher tracks every slot during a touch and, on release, if at least
three were down and moved predominantly horizontally, dispatches Hyprland's
next/previous workspace.

Direction is mapped through the current output transform stored by
tablet-orientation in ~/.local/state/omarchy/tablet-transform.
"""
import os
import select
import struct
import subprocess
import time
from pathlib import Path

FMT = "<QQHHI"
SIZE = struct.calcsize(FMT)
DEV_NAME = "mtk-tpd"
TRANSFORM = Path("/home/hypr/.local/state/omarchy/tablet-transform")
LOG = Path("/tmp/three-finger.log")

EV_SYN = 0
EV_KEY = 1
EV_ABS = 3
ABS_MT_SLOT = 47
ABS_MT_POSITION_X = 53
ABS_MT_POSITION_Y = 54
ABS_MT_BLAST_WIDTH = 57
BTN_TOUCH = 0x14A

# Minimum horizontal travel (panel pixels) and horizontal dominance
MIN_TRAVEL = 260
DOMINANCE = 2.0


def find_device(devices="/proc/bus/input/devices", name=DEV_NAME):
    """Return /dev/input/eventN for the evdev device named `name`, or None."""
    current = None
    try:
        text = Path(devices).read_text()
    except OSError:
        return None
    for line in text.splitlines():
        if line.startswith('N: Name="'):
            current = line.split('"')[1]
        elif line.startswith("H: Handlers=") and current == name:
            for token in line.split("Handlers=", 1)[1].split():
                if token.startswith("event"):
                    return "/dev/input/" + token
    return None


def hypr_env():
    env = dict(os.environ)
    runtime = "/run/user/1001"
    env["XDG_RUNTIME_DIR"] = runtime
    env["DBUS_SESSION_BUS_ADDRESS"] = f"unix:path={runtime}/bus"
    run_dir = Path(runtime) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env["HYPRLAND_INSTANCE_SIGNATURE"] = sigs[-1]
    return env


def log(msg):
    with LOG.open("a") as f:
        f.write(f"{time.strftime('%H:%M:%S')} {msg}\n")


def workspace(direction):
    """direction = +1 (next) or -1 (previous). r+1/r-1 includes empty workspaces."""
    target = "r+1" if direction > 0 else "r-1"
    code = f'hl.dispatch(hl.dsp.focus({{ workspace = "{target}" }}))'
    subprocess.run(["hyprctl", "eval", code], env=hypr_env(),
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def screen_delta(raw_dx, raw_dy, transform):
    """Convert panel-space delta to (screen_dx, screen_dy)."""
    return {
        0: (raw_dx, raw_dy),
        1: (-raw_dy, raw_dx),
        2: (-raw_dx, -raw_dy),
        3: (raw_dy, -raw_dx),
    }.get(transform, (raw_dx, raw_dy))


def main():
    dev = None
    while dev is None:
        dev = find_device()
        if dev is None:
            log(f"waiting for {DEV_NAME} evdev device")
            time.sleep(2)
    fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
    log(f"watching {dev} ({SIZE}-byte events)")

    slots = {}
    cur_slot = 0
    btn_touch = 0
    active = False
    start_avg = None
    last_avg = None
    had_multi = False
    last_motion = time.monotonic()
    missing_since = 0

    def reset():
        nonlocal active, start_avg, last_avg, had_multi
        active = False
        start_avg = None
        last_avg = None
        had_multi = False
        # Keep the last x/y: evdev only sends values that changed, so a new
        # contact on a reused slot may act on coordinates from the old touch.
        for s in slots.values():
            s["active"] = False

    def slot():
        return slots.setdefault(cur_slot, {"x": None, "y": None, "active": False})

    def avg():
        pts = [(s["x"], s["y"]) for s in slots.values()
               if s["active"] and s["x"] is not None and s["y"] is not None]
        if len(pts) < 3:
            return None
        return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))

    try:
        while True:
            if not select.select([fd], [], [], 1.0)[0]:
                if active and time.monotonic() - last_motion > 1.0:
                    reset()
                if not os.path.exists(dev) and time.monotonic() - missing_since > 2:
                    log(f"{dev} disappeared; reopening")
                    os.close(fd)
                    dev = None
                    while dev is None:
                        dev = find_device()
                        if dev is None:
                            time.sleep(2)
                    fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
                    log(f"watching {dev}")
                    reset()
                continue
            try:
                data = os.read(fd, SIZE * 256)
            except OSError:
                continue
            if not data:
                if time.monotonic() - missing_since > 2:
                    log(f"{dev} read EOF; reopening")
                    os.close(fd)
                    dev = None
                    while dev is None:
                        dev = find_device()
                        if dev is None:
                            time.sleep(2)
                    fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
                    log(f"watching {dev}")
                    reset()
                missing_since = time.monotonic()
                continue
            missing_since = time.monotonic()

            for off in range(0, len(data) - SIZE + 1, SIZE):
                sec, usec, typ, code, val = struct.unpack_from(FMT, data, off)

                if typ == EV_KEY and code == BTN_TOUCH:
                    btn_touch = val
                    if val == 1 and not active:
                        active = True
                        start_avg = None
                        last_avg = None
                        had_multi = False
                        last_motion = time.monotonic()
                    elif val == 0 and active:
                        # Evaluate completed gesture
                        if had_multi and start_avg and last_avg:
                            try:
                                transform = int(TRANSFORM.read_text().strip()) % 4
                            except (OSError, ValueError):
                                transform = 3
                            dx, dy = screen_delta(last_avg[0] - start_avg[0],
                                                  last_avg[1] - start_avg[1], transform)
                            if abs(dx) >= MIN_TRAVEL and abs(dx) > DOMINANCE * abs(dy):
                                direction = -1 if dx < 0 else 1
                                log(f"3+ finger swipe dx={dx:.0f} dy={dy:.0f} "
                                    f"transform={transform} -> workspace {direction:+d}")
                                workspace(direction)
                            else:
                                log(f"3+ finger ignored dx={dx:.0f} dy={dy:.0f}")
                        reset()
                    continue

                if typ == EV_ABS:
                    if code == ABS_MT_SLOT:
                        cur_slot = val
                    elif code == ABS_MT_BLAST_WIDTH:
                        slot()["active"] = (val < 0x80000000)
                    elif code == ABS_MT_POSITION_X:
                        slot()["x"] = val
                    elif code == ABS_MT_POSITION_Y:
                        slot()["y"] = val
                    continue

                if typ == EV_SYN and active:
                    last_motion = time.monotonic()
                    a = avg()
                    if a:
                        had_multi = True
                        if start_avg is None:
                            start_avg = a
                        last_avg = a
    finally:
        os.close(fd)


if __name__ == "__main__":
    main()
