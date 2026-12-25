-- T1101 final override, loaded from hyprland.lua after default.hypr.toggles.
-- Glassy toggles (for example dock-glassy) require default.hypr.glass, which
-- resets blur to Omarchy's heavier 2-pass size-4 defaults after looknfeel.lua.
hl.config({ decoration = { blur = { enabled = true, passes = 1, size = 2 } } })
