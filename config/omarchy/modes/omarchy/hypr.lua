-- Omarchy mode — restore default window style (no rounding, gray border, horizontal slide) + fade for bar
hl.config({
  decoration = {
    rounding = 0,
    rounding_power = 2,
  },
  general = {
    border_size = 2,
    col = {
      active_border = { colors = { "rgba(89b4faee)", "rgba(F5C2E7ee)" }, angle = 25 },
      inactive_border = "rgba(595959aa)",
    },
    gaps_in = 5,
    gaps_out = 10,
  },
})
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "layers", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.layer_rule({ match = { namespace = "omarchy-bar" }, no_anim = false, animation = "fade" })
hl.layer_rule({ match = { namespace = "omarchy-background" }, no_anim = false, animation = "fade" })
-- Restore Omarchy power menu (overrides Caelestia's session bind)
hl.unbind("XF86PowerOff")
hl.bind("XF86PowerOff", hl.dsp.exec_cmd("omarchy-menu toggle system"))
-- Restore Omarchy app menu for SUPER+SPACE
hl.unbind("SUPER + SPACE")
hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("omarchy-menu toggle"))
-- Restore wallpaper cycling (overridden by caelestia/end4 modes)
hl.unbind("SUPER + Up")
hl.unbind("SUPER + Down")
hl.bind("SUPER + Up", hl.dsp.exec_cmd("omarchy-theme-bg-next"))
hl.bind("SUPER + Down", hl.dsp.exec_cmd("omarchy-theme-bg-prev"))


-- Floating-window titlebar (hyprbars): Omarchy loads omarchy-hyprland-titlebars
-- and enables it for every floating window. Disable it so no title bar (with
-- the X close button) is shown; close windows with SUPER + W / SUPER + Q etc.
-- bar_color is also pinned to the theme background as a safety net: the theme
-- has no lighter_background, so Omarchy would otherwise fall back to the cream
-- selection color if hyprbars were re-enabled.
hl.config({
  plugin = {
    hyprbars = {
      enabled = false,
      bar_color = "rgb(1,1,1)",
    },
  },
})
