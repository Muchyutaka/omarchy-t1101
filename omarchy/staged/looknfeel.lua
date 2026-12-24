-- T1101: keep Omarchy's default look'n'feel (blur and animations ON with
-- Zink/PanVK hardware acceleration) and only override the hardware cursor.
-- (Matches the live working desktop; supersedes the old llvmpipe-era override.)
hl.config({ cursor = { no_hardware_cursors = true } })

-- Mali-G57 MC2 / Zink: Omarchy's 2-pass size-4 blur dominates compositor GPU
-- time (~16 fps in egl-wayland-test, ~12 fps in framebench). Measured on
-- 2026-12-24: 1 pass at size 2 keeps the frosted look for a small gain, while
-- disabling blur entirely gives ~25-35 / ~45 fps. Scale 1 / 2 did not help.
hl.config({ decoration = { blur = { enabled = true, passes = 1, size = 2 } } })
