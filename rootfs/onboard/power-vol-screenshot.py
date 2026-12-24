#!/usr/bin/env python3
"""Power + Volume Down -> full-screen screenshot on the T1101.

The power key (/dev/input/event0, KEY_POWER) is grabbed so Hyprland does not
also open its power menu on the combo. A short power-key press on its own
still opens Omarchy's system menu, matching the default XF86PowerOff binding.
Volume Down (/dev/input/event1) is read without a grab so normal volume
adjustment keeps working.
"""

import datetime
import fcntl
import os
import select
import struct
import subprocess
import time

DEV_POWER = "/dev/input/event0"
DEV_VOLDOWN = "/dev/input/event1"
KEY_POWER = 116
KEY_VOLDOWN = 114
EV_KEY = 1
EVIOCGRAB = 0x40044590
EVENT_SIZE = struct.calcsize("llHHI")  # 24 bytes on aarch64
SHOT_DIR = "/home/hypr/Pictures/Screenshots"
COMBO_WINDOW = 0.6
POWER_MENU_MAX_HOLD = 1.5

ENV = {
    "PATH": "/usr/bin:/bin",
    "HOME": "/home/hypr",
    "USER": "hypr",
    "LOGNAME": "hypr",
    "XDG_RUNTIME_DIR": "/run/user/1001",
    "DBUS_SESSION_BUS_ADDRESS": "unix:path=/run/user/1001/bus",
    "WAYLAND_DISPLAY": "wayland-1",
    "XDG_CURRENT_DESKTOP": "Hyprland",
    "OMARCHY_PATH": "/usr/share/omarchy",
}


def log(msg):
    print(f"power-vol-screenshot: {msg}", flush=True)


def run_as_hypr(argv, timeout=20):
    env_args = [f"{k}={v}" for k, v in ENV.items()]
    cmd = ["runuser", "-u", "hypr", "--", "env", *env_args, *argv]
    try:
        return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                              text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as exc:
        log(f"command failed ({argv[0]}): {exc}")
        return None


def take_screenshot():
    os.makedirs(SHOT_DIR, exist_ok=True)
    try:
        os.chown(SHOT_DIR, 1001, 1001)
    except OSError:
        pass
    name = datetime.datetime.now().strftime("t1101-%Y%m%d-%H%M%S.png")
    path = os.path.join(SHOT_DIR, name)
    p = run_as_hypr(["grim", path], timeout=15)
    if p is not None and p.returncode == 0 and os.path.isfile(path) and os.path.getsize(path) > 0:
        log(f"saved {path}")
    else:
        err = (p.stderr or p.stdout).strip() if p else "no result"
        log(f"grim failed: {err}")


def open_dev(path, grab=False):
    fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC)
    if grab:
        fcntl.ioctl(fd, EVIOCGRAB, 1)
    return fd


def main():
    while True:
        fd_power = None
        fd_vol = None
        power_down = False
        power_down_at = 0.0
        vol_down = False
        vol_down_at = 0.0
        fired = False
        try:
            fd_power = open_dev(DEV_POWER, grab=True)
            fd_vol = open_dev(DEV_VOLDOWN)
            log("listening on KEY_POWER + KEY_VOLUMEDOWN")

            def handle(code, value):
                nonlocal power_down, power_down_at, vol_down, vol_down_at, fired
                now = time.monotonic()
                if code == KEY_VOLDOWN:
                    if value == 1:
                        if not vol_down:
                            vol_down = True
                            vol_down_at = now
                        if power_down and not fired and now - power_down_at <= COMBO_WINDOW:
                            fired = True
                            take_screenshot()
                    elif value == 0:
                        vol_down = False
                elif code == KEY_POWER:
                    if value == 1:
                        if not power_down:
                            power_down = True
                            power_down_at = now
                            fired = False
                        if vol_down and not fired and now - vol_down_at <= COMBO_WINDOW:
                            fired = True
                            take_screenshot()
                    elif value == 0 and power_down:
                        if not fired and now - power_down_at <= POWER_MENU_MAX_HOLD:
                            run_as_hypr(["omarchy-menu", "toggle", "system"])
                        power_down = False
                        fired = False

            while True:
                try:
                    ready, _, _ = select.select([fd_power, fd_vol], [], [], 1.0)
                except (OSError, ValueError) as exc:
                    raise OSError(f"select: {exc}") from exc
                if power_down and time.monotonic() - power_down_at > 5.0:
                    power_down = False
                    fired = False
                for fd in ready:
                    try:
                        data = os.read(fd, 4096)
                    except BlockingIOError:
                        continue
                    if not data:
                        raise OSError("input device closed")
                    for off in range(0, len(data) - EVENT_SIZE + 1, EVENT_SIZE):
                        _, _, ev_type, code, value = struct.unpack_from("llHHI", data, off)
                        if ev_type == EV_KEY and code in (KEY_POWER, KEY_VOLDOWN) and value in (0, 1):
                            handle(code, value)
        except OSError as exc:
            log(f"input error: {exc}; reopening")
            time.sleep(0.5)
        finally:
            for fd in (fd_power, fd_vol):
                if fd is not None:
                    try:
                        os.close(fd)
                    except OSError:
                        pass


if __name__ == "__main__":
    main()
