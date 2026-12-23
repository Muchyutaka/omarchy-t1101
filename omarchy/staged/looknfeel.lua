-- T1101: keep Omarchy's default look'n'feel (blur and animations ON with
-- Zink/PanVK hardware acceleration) and only override the hardware cursor.
-- (Matches the live working desktop; supersedes the old llvmpipe-era override.)
hl.config({ cursor = { no_hardware_cursors = true } })
