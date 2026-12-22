#!/usr/bin/env python3
"""Show a Gboard-style down-arrow dismiss key only while squeekboard is open.

Unlike a permanent button, this window is completely hidden when the keyboard
is closed. Placed in the empty bottom-right area of the squeekboard layout so
it does not cover any key.
"""
import subprocess
import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gtk, GLib

ENV = {
    "XDG_RUNTIME_DIR": "/run/user/1001",
    "DBUS_SESSION_BUS_ADDRESS": "unix:path=/run/user/1001/bus",
    "PATH": "/usr/bin",
}

def gdbus(*args):
    return subprocess.run(
        ["gdbus", "call", "--session", "--dest", "sm.puri.OSK0",
         "--object-path", "/sm/puri/OSK0", *args],
        env=ENV, capture_output=True, text=True).stdout

def main():
    win = Gtk.Window(type=Gtk.WindowType.TOPLEVEL)
    win.set_title("OSK-DISMISS")
    win.set_decorated(False)
    win.set_keep_above(True)
    win.set_skip_taskbar_hint(True)
    win.set_skip_pager_hint(True)
    win.set_resizable(False)
    win.set_default_size(44, 44)
    win.stick()

    css = Gtk.CssProvider()
    css.load_from_data(
        b"button { background: rgba(45,50,68,0.85); color: #cdd6f4; "
        b"border: 1px solid rgba(205,214,244,0.25); border-radius: 10px; "
        b"font-size: 22px; } button:hover { background: rgba(70,78,105,0.95); }"
    )
    Gtk.StyleContext.add_provider_for_screen(
        Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
    )
    btn = Gtk.Button(label="⌄")
    btn.set_tooltip_text("Hide keyboard")
    btn.connect("clicked", lambda *_: gdbus("--method", "sm.puri.OSK0.SetVisible", "false"))
    win.add(btn)
    win.show_all()

    display = Gdk.Display.get_default()
    monitor = display.get_primary_monitor() or display.get_monitor(0)
    geom = monitor.get_geometry()
    # bottom-right corner of the logical 1280x800 screen, in the empty margin
    win.move(geom.x + 1220, geom.y + 740)

    def sync():
        if "true" in gdbus("--method", "org.freedesktop.DBus.Properties.Get",
                           "sm.puri.OSK0", "Visible"):
            win.show_all()
            win.present()
        else:
            win.hide()
        return True

    GLib.timeout_add(300, sync)
    sync()
    Gtk.main()

if __name__ == "__main__":
    main()
