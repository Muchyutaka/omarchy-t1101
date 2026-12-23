#!/usr/bin/python
"""TECNO T1101 hall smart-cover watcher.

Mirror of the Android hallcoverfix Magisk module's service.sh, adapted for
Linux/Omarchy: watches the hall_1 evdev device for cover-close (0xfd) and
cover-open (0xfc) key events and turns the DSI-1 display off/on via Hyprland
DPMS (using a short hl.timer, as recommended for 0.57's dpms dispatcher).
"""
import os
from pathlib import Path
import select
import struct
import subprocess
import time

EV_KEY = 1
COVER_OPEN = 0xFC
COVER_CLOSED = 0xFD
EVENT_FMT = "<llHhh"
EVENT_SIZE = struct.calcsize(EVENT_FMT)


def hall_device():
    # Find the eventN handler belonging to hall_1.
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


def dpms(action):
    code = (
        'hl.timer(function() '
        f'hl.dispatch(hl.dsp.dpms({{ action = "{action}" }})) '
        'end, { timeout = 150, type = "oneshot" })'
    )
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
    run_dir = Path(env["XDG_RUNTIME_DIR"]) / "hypr"
    sigs = sorted(p.name for p in run_dir.iterdir() if p.is_dir()) if run_dir.exists() else []
    if sigs:
        env.setdefault("HYPRLAND_INSTANCE_SIGNATURE", sigs[-1])
    subprocess.run(["hyprctl", "eval", code], env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def main():
    dev = hall_device()
    if not dev:
        return
    fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
    log = Path("/tmp/hall-cover.log")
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
                with log.open("a") as f:
                    f.write(f"{time.strftime('%H:%M:%S')} code={code:#x}\n")
                if code == COVER_CLOSED:
                    dpms("disable")
                elif code == COVER_OPEN:
                    dpms("enable")
    finally:
        os.close(fd)


if __name__ == "__main__":
    main()
