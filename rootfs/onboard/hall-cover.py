#!/usr/bin/python
"""
TECNO T1101 hall smart-cover watcher.

Port of the hallcoverfix Magisk module's service.sh:
  00fd DOWN -> KEYCODE_SLEEP  (cover closed -> screen OFF)
  00fc DOWN -> KEYCODE_WAKEUP (cover open   -> screen ON)

Uses the correct 64-bit Linux input_event layout: <QQHHI (24 bytes).
"""
import os
from pathlib import Path
import select
import struct
import subprocess
import time

EV_KEY = 1
FMT = "<QQHHI"
SIZE = struct.calcsize(FMT)

COVER_CLOSED = 0xFD   # KEYCODE_SLEEP (223)
COVER_OPEN = 0xFC     # KEYCODE_WAKEUP (224)

HALL_DEV = "/dev/input/event5"
LOG = Path("/tmp/hall-cover.log")


def hypr_env():
    """Always target the hypr user's runtime dir, overriding root's /run/user/0."""
    env = dict(os.environ)
    runtime = "/run/user/1001"
    env["XDG_RUNTIME_DIR"] = runtime
    env["DBUS_SESSION_BUS_ADDRESS"] = f"unix:path={runtime}/bus"
    run_dir = Path(runtime) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env["HYPRLAND_INSTANCE_SIGNATURE"] = sigs[-1]
    return env


def dpms(action):
    """action = 'disable' (screen OFF) or 'enable' (screen ON)."""
    code = f'hl.dispatch(hl.dsp.dpms({{ action = "{action}" }}))'
    subprocess.run(["hyprctl", "eval", code], env=hypr_env(),
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def find_hall_device():
    blocks = Path("/proc/bus/input/devices").read_text().split("\n\n")
    for block in blocks:
        if 'N: Name="hall_1"' not in block:
            continue
        for line in block.splitlines():
            if line.startswith("H: Handlers="):
                for token in line.split():
                    if token.startswith("event"):
                        return f"/dev/input/{token}"
    return None


def log(msg):
    with LOG.open("a") as f:
        f.write(f"{time.strftime('%H:%M:%S')} {msg}\n")


def main():
    dev = find_hall_device()
    if not dev:
        log("hall_1 device not found")
        return
    fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
    log(f"watching {dev} ({SIZE}-byte events, 0xFD=closed, 0xFC=open)")
    try:
        while True:
            if not select.select([fd], [], [], 1.0)[0]:
                continue
            try:
                data = os.read(fd, SIZE * 64)
            except OSError:
                continue
            for off in range(0, len(data) - SIZE + 1, SIZE):
                sec, usec, typ, code, val = struct.unpack_from(FMT, data, off)
                if typ != EV_KEY or val != 1:
                    continue  # only DOWN, matching getevent *DOWN* in service.sh
                if code == COVER_CLOSED:
                    log(f"0xFD DOWN -> screen OFF")
                    dpms("disable")
                elif code == COVER_OPEN:
                    log(f"0xFC DOWN -> screen ON")
                    dpms("enable")
    finally:
        os.close(fd)


if __name__ == "__main__":
    main()
