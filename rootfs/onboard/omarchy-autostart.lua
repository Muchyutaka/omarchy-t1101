-- T1101: keep compositor GPU variables out of application services.
-- Based on Omarchy 4.6.1 default/hypr/autostart.lua; wraps startup commands
-- in app-env so Quickshell and GTK/Qt apps render correctly while Hyprland
-- composites on Zink + PanVK.
local function app(command)
  local quoted = "\x27" .. command:gsub("\x27", "\x27\\\x27\x27") .. "\x27"
  hl.exec_cmd("/opt/omarchy-tablet/gpu/app-env sh -c " .. quoted)
end

hl.on("hyprland.start", function()
  app("systemctl --user unset-environment GALLIUM_DRIVER GBM_ALWAYS_SOFTWARE VK_DRIVER_FILES PAN_I_WANT_A_BROKEN_VULKAN_DRIVER PANVK_KBASE_USER_CACHE_SYNC AQ_TABLET_ZINK_PRIMARY TABLET_FINISH_SOFTWARE_FRAMES && dbus-update-activation-environment --systemd --all")
  app("omarchy-launch-shell")
  app("omarchy-provision-first-run")
  app("dbus-update-activation-environment --systemd --all; omarchy-provision-next-boot; sleep 2; systemctl --user start omarchy-browser-prewarm.service")
  app("omarchy-powerprofiles-init")
  app("omarchy-hyprland-software-rendering")
  app(o.launch("omarchy-hyprland-monitor-watch"))
  app("sleep 2 && " .. o.launch("omarchy-drive-automount"))
  app("sleep 2 && omarchy-hook post-boot")
end)
