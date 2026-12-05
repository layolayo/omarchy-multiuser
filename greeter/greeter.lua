-- Minimal Hyprland config for the omarchy-multiuser login screen.
-- Mirrors /usr/share/omarchy/default/splash/greeter.lua while launching
-- the multi-user Quickshell UI.

hl.config({
  input = {
    kb_layout = os.getenv("OMARCHY_SPLASH_XKBLAYOUT") or "us",
    kb_variant = os.getenv("OMARCHY_SPLASH_XKBVARIANT") or "",
    kb_options = "",
  },

  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    background_color = "rgb(000000)",
    force_default_wallpaper = 0,
    disable_watchdog_warning = true,
  },

  animations = {
    enabled = false,
  },

  cursor = {
    invisible = true,
    inactive_timeout = 3,
    hide_on_key_press = true,
  },

  ecosystem = {
    no_update_news = true,
    no_donation_nag = true,
  },
})

if hl.get_config("misc.startup_hold_layer") ~= nil then
  hl.config({ misc = { startup_hold_layer = "overlay:omarchy-splash" } })
end

local ui_path = os.getenv("OMARCHY_MULTIUSER_GREETER_UI")
  or "/usr/share/omarchy-multiuser/greeter/ui/greeter.qml"

hl.on("hyprland.start", function()
  hl.exec_cmd("quickshell --path " .. ui_path .. "; hyprctl dispatch 'hl.dsp.exit()'")
end)
