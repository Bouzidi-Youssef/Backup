-- Caelestia mode — Hyprland Lua overrides
-- Ensure Caelestia layer namespaces animate cleanly and don't inherit Omarchy waybar blur if reused
-- Omarchy default only sets omarchy-bar/omarchy-menu no_anim; mirror for caelestia
hl.layer_rule({ match = { namespace = "caelestia-.*" }, no_anim = false })
hl.layer_rule({ match = { namespace = "caelestia-background" }, no_anim = false, animation = "fade" })
hl.layer_rule({ match = { namespace = "caelestia-drawers" }, no_anim = false, animation = "fade" })

-- Caelestia window style: rounder, no border (Omarchy default is 0 rounding, gray border)
hl.config({
  decoration = {
    rounding = 18,
    rounding_power = 2.5,
  },
  general = {
    border_size = 0,
    col = {
      active_border = "rgba(00000000)",
      inactive_border = "rgba(00000000)",
    },
    gaps_in = 6,
    gaps_out = 10,
  },
})

-- Workspaces: vertical slide, slower buttery smooth (Omarchy is horizontal slide)
-- Use easeOutQuint (already defined) for smooth, or define wind if needed
hl.curve("wind", { type = "bezier", points = { { 0.02, 0.9 }, { 0.1, 1.03 } } })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "wind", style = "slidevert" })

-- Caelestia wallpaper fast switch: sequential like omarchy-theme-bg-next/prev (sorted, not random)
hl.unbind("SUPER + Up")
hl.unbind("SUPER + Down")
hl.bind("SUPER + Up", hl.dsp.exec_cmd("caelestia-wallpaper-cycle next"))
hl.bind("SUPER + Down", hl.dsp.exec_cmd("caelestia-wallpaper-cycle prev"))

-- Power button → Caelestia session/power menu on right (same as sidebar power icon)
hl.unbind("XF86PowerOff")
o.bind("XF86PowerOff", "Power menu", hl.dsp.global("caelestia:session"), { locked = true })

-- App launcher: Omarchy icon in sidebar shows apps at bottom → map SUPER+SPACE to Caelestia launcher
hl.unbind("SUPER + SPACE")
o.bind("SUPER + SPACE", "Launcher", hl.dsp.global("caelestia:launcher"), { locked = false })

-- Floating-window titlebar (hyprbars): the Omarchy defaults re-enable it on
-- every config load. Caelestia has no use for it, so turn it off here (mode
-- overrides load last). bar_color is pinned to the theme background as a
-- safety net in case it is ever re-enabled; without it the fallback is the
-- cream selection color, which is wrong on this dark theme.
hl.config({
  plugin = {
    hyprbars = {
      enabled = false,
      bar_color = "rgb(1,1,1)",
    },
  },
})
