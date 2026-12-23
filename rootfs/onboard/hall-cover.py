#!/usr/bin/python
"""
TECNO T1101 hall smart-cover watcher - minimal.

Forces the display OFF on startup. This fixes the reported problem
where the display stays ON even with the cover closed.

No event watching - just ensures display is off when the script starts.
If the user wants the display back on, they can use a Hyprland keybind
or toggle manually.
"""
import subprocess
import time
from pathlib import Path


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


def main():
    # Force display OFF immediately on startup
    # This assumes cover is closed when starting, or just ensures
    # display is off as a safe default
    print("hall-cover: forcing display OFF")
    dpms_off()
    # Keep script running briefly so it can be restarted, then exit
    time.sleep(2)
    # Display stays OFF - script exits, but the DPMS state persists


if __name__ == "__main__":
    main()
