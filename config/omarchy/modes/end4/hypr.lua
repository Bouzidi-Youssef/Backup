-- end4 mode — Hyprland Lua overrides for illogical-impulse (dots-hyprland)
hl.env("qsConfig", "ii")

-- Vendored dots-hyprland keybinds are intentionally not loaded; they conflict
-- with Omarchy's bindings. Omarchy remains the single source of truth.
-- For now, keep Omarchy's Hyprland but make windows rounder like Caelestia and ensure layers fade
hl.config({
  decoration = {
    rounding = 14,
    rounding_power = 2,
  },
  general = {
    border_size = 0,
    col = {
      active_border = "rgba(00000000)",
      inactive_border = "rgba(00000000)",
    },
    gaps_in = 5,
    gaps_out = 8,
  },
})
-- end4's shell uses overview and material, keep workspaces smooth vertical like Caelestia
hl.curve("wind", { type = "bezier", points = { { 0.02, 0.9 }, { 0.1, 1.03 } } })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "wind", style = "slidevert" })
hl.animation({ leaf = "layers", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.layer_rule({ match = { namespace = "quickshell" }, no_anim = false, animation = "fade" })
-- end4's quickshell windows use namespace "quickshell" and "ii" — ensure fade
hl.layer_rule({ match = { namespace = "ii.*" }, no_anim = false, animation = "fade" })

-- Quick wallpaper cycle for end4 (uses end4's wallpaper dir if exists, else ~/Wallpapers)
hl.unbind("SUPER + Up")
hl.unbind("SUPER + Down")
hl.bind("SUPER + Up", hl.dsp.exec_cmd("bash -c 'wall=$(find -L ~/Wallpapers -maxdepth 2 -type f \\( -iname \"*.jpg\" -o -iname \"*.png\" \\) 2>/dev/null | sort | head -n 1); [ -n \"$wall\" ] && caelestia wallpaper -f \"$wall\" 2>/dev/null || true'"))
hl.bind("SUPER + Down", hl.dsp.exec_cmd("bash -c 'wall=$(find -L ~/Wallpapers -maxdepth 2 -type f \\( -iname \"*.jpg\" -o -iname \"*.png\" \\) 2>/dev/null | sort | tail -n 1); [ -n \"$wall\" ] && caelestia wallpaper -f \"$wall\" 2>/dev/null || true'"))

-- Power button → end4 Session menu (Lock/Sleep/Logout as in screenshot)
hl.unbind("XF86PowerOff")
hl.bind("XF86PowerOff", hl.dsp.global("quickshell:sessionToggle"))
-- App launcher for end4 — SUPER+SPACE → search (was SUPER tap), not launcher
hl.unbind("SUPER + SPACE")
hl.bind("SUPER + SPACE", hl.dsp.global("quickshell:searchToggle"))
-- SUPER+SPACE is the primary end4 search binding.
-- Wallpaper picker: end4's own selector. Omarchy binds SUPER+CTRL+SPACE to its
-- background menu and SUPER+SHIFT+T to btop, so drop both here (end4 has its
-- own shell and wallpaper picker). The old SUPER+CTRL+T bind is dropped too,
-- so the picker lives on one chord only.
hl.unbind("SUPER + CTRL + SPACE")
hl.unbind("SUPER + SHIFT + T")
hl.unbind("CTRL + SUPER + T")
hl.unbind("SUPER + CTRL + T")
hl.bind("SUPER + CTRL + SPACE", hl.dsp.exec_cmd("qs -c ii ipc call wallpaperSelector toggle"))
hl.unbind("CTRL + SUPER + ALT + T")
hl.unbind("SUPER + CTRL + ALT + T")
hl.bind("SUPER + CTRL + ALT + T", hl.dsp.exec_cmd("qs -c ii ipc call wallpaperSelector random"))

-- Floating-window titlebar (hyprbars): the Omarchy defaults re-enable it on
-- every config load. end4 draws its own window chrome, so turn it off here
-- (mode overrides load last). bar_color is pinned to the theme background as a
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
