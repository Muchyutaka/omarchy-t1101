-- T1101: full GPU desktop (Zink + PanVK). Clear compositor-only variables
-- from the user manager, then import the GPU application profile so apps
-- launched from the shell inherit Zink/kopper instead of raw Zink/llvmpipe.
-- Based on Omarchy 4.6.2 default/hypr/autostart.lua.
local function app(command)
  local quoted = "\x27" .. command:gsub("\x27", "\x27\\\x27\x27") .. "\x27"
  hl.exec_cmd("/opt/omarchy-tablet/gpu/app-env sh -c " .. quoted)
end

hl.on("hyprland.start", function()
  app("systemctl --user unset-environment GALLIUM_DRIVER GBM_ALWAYS_SOFTWARE VK_DRIVER_FILES PAN_I_WANT_A_BROKEN_VULKAN_DRIVER PANVK_KBASE_USER_CACHE_SYNC AQ_TABLET_ZINK_PRIMARY TABLET_FINISH_SOFTWARE_FRAMES MESA_LOADER_DRIVER_OVERRIDE PANVK_KBASE_DRI3 LIBGL_ALWAYS_SOFTWARE LD_PRELOAD && /opt/omarchy-tablet/gpu/app-env sh -c \x27systemctl --user import-environment GALLIUM_DRIVER LIBGL_ALWAYS_SOFTWARE MESA_LOADER_DRIVER_OVERRIDE GBM_ALWAYS_SOFTWARE VK_DRIVER_FILES PAN_I_WANT_A_BROKEN_VULKAN_DRIVER PANVK_KBASE_USER_CACHE_SYNC PANVK_KBASE_DRI3 LD_PRELOAD && dbus-update-activation-environment --systemd --all\x27")
  app("omarchy-launch-shell")
  app("omarchy-provision-first-run")
  app("dbus-update-activation-environment --systemd --all; omarchy-provision-next-boot; sleep 2; systemctl --user start omarchy-browser-prewarm.service")
  app("omarchy-powerprofiles-init")
  app("omarchy-hyprland-software-rendering")
  app(o.launch("omarchy-hyprland-monitor-watch"))
  app("sleep 2 && " .. o.launch("omarchy-drive-automount"))
  app("sleep 2 && omarchy-hook post-boot")
end)
