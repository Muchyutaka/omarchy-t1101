-- T1101: keep Omarchy's default look'n'feel (blur and animations ON with
-- Zink/PanVK hardware acceleration) and only override the hardware cursor.
-- (Matches the live working desktop; supersedes the old llvmpipe-era override.)
hl.config({ cursor = { no_hardware_cursors = true } })

-- Mali-G57 MC2 / Zink: keep blur enabled but as light as measured. Omarchy's
-- 2-pass size-4 blur dominates compositor GPU time (~16 fps in
-- egl-wayland-test, ~12 fps in framebench). 2026-12-24: blur off gives
-- ~31-33 / ~45-49 fps; 1 light pass (passes=1, size=2) is the compromise the
-- user chose (~18-20 / ~13-17 fps), and scale 1 / 2 gave no consistent gain.
-- Animations off did not improve frame time, so they stay on.
hl.config({ decoration = { blur = { enabled = true, passes = 1, size = 2 } } })
