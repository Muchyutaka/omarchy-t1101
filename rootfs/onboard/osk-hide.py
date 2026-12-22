#!/usr/bin/env python3
"""Hide squeekboard when a left-click lands on empty wallpaper.

Called from a non-consuming Hyprland mouse:272 bind, so normal clicks inside
windows pass through untouched. Only acts when the OSK is currently visible.
"""
import glob
import json
import os
import subprocess

ENV = dict(os.environ)
ENV.setdefault("XDG_RUNTIME_DIR", "/run/user/1001")
ENV.setdefault("DBUS_SESSION_BUS_ADDRESS", "unix:path=/run/user/1001/bus")
if not ENV.get("HYPRLAND_INSTANCE_SIGNATURE"):
    sigs = sorted(glob.glob("/run/user/1001/hypr/*"))
    if sigs:
        ENV["HYPRLAND_INSTANCE_SIGNATURE"] = os.path.basename(sigs[-1])

def hyprctl(*args):
    return subprocess.run(["hyprctl", *args], env=ENV,
                          capture_output=True, text=True).stdout

def gdbus(*args):
    return subprocess.run(
        ["gdbus", "call", "--session", "--dest", "sm.puri.OSK0",
         "--object-path", "/sm/puri/OSK0", *args],
        env=ENV, capture_output=True, text=True).stdout

def main():
    if "true" not in gdbus(
        "--method", "org.freedesktop.DBus.Properties.Get",
        "sm.puri.OSK0", "Visible"
    ):
        return

    pos = hyprctl("cursorpos").strip()
    try:
        cx, cy = (float(v.strip()) for v in pos.split(","))
    except ValueError:
        return

    try:
        clients = json.loads(hyprctl("clients", "-j"))
    except ValueError:
        return

    for c in clients:
        if not c.get("mapped") or c.get("hidden"):
            continue
        x, y = c.get("at", [0, 0])
        w, h = c.get("size", [0, 0])
        if x <= cx <= x + w and y <= cy <= y + h:
            return  # click inside a window; let the app handle it

    gdbus("--method", "sm.puri.OSK0.SetVisible", "false")

if __name__ == "__main__":
    main()
