#!/usr/bin/env python3
"""T1101 on-screen keyboard toggle button.

A tiny always-on-top touch button for apps (Chrome, terminals) that do not
reliably emit Wayland text-input focus events. Calls the existing
/opt/omarchy-tablet/keyboard-toggle.sh on click.
"""
import subprocess
import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gtk, GLib

TOGGLE = "/opt/omarchy-tablet/keyboard-toggle.sh"

def main():
    win = Gtk.Window(type=Gtk.WindowType.TOPLEVEL)
    win.set_title("OSK")
    win.set_decorated(False)
    win.set_keep_above(True)
    win.set_skip_taskbar_hint(True)
    win.set_skip_pager_hint(True)
    win.set_resizable(False)
    win.set_default_size(54, 46)
    win.stick()

    css = Gtk.CssProvider()
    css.load_from_data(
        b"button { background: rgba(30,34,48,0.85); color: #cdd6f4; "
        b"border: 1px solid rgba(205,214,244,0.35); border-radius: 10px; "
        b"font-size: 18px; font-weight: bold; } "
        b"button:hover { background: rgba(60,68,96,0.95); }"
    )
    Gtk.StyleContext.add_provider_for_screen(
        Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
    )

    btn = Gtk.Button(label="OSK")
    btn.set_tooltip_text("Show/hide on-screen keyboard")
    btn.connect("clicked", lambda *_: subprocess.Popen([TOGGLE],
                                                       stdout=subprocess.DEVNULL,
                                                       stderr=subprocess.DEVNULL))
    win.add(btn)
    win.show_all()

    # Place below the top bar, near the right edge (scale with output size).
    display = Gdk.Display.get_default()
    monitor = display.get_primary_monitor() or display.get_monitor(0)
    geom = monitor.get_geometry()
    win.move(geom.x + geom.width - 66, geom.y + 42)
    Gtk.main()

if __name__ == "__main__":
    main()
