-- Migrated from input.conf during Omarchy 4 (quattro) upgrade.
hl.config({
  input = {
    kb_layout = "fr,ara",
    kb_options = "caps:lock,grp:alt_shift_toggle",
    repeat_rate = 40,
    repeat_delay = 250,
    numlock_by_default = true,
    touchpad = {
      natural_scroll = true,
      clickfinger_behavior = true,
      scroll_factor = 0.4,
    },
  },
})

o.window("(Alacritty|kitty|foot)", { scroll_touchpad = 1.5 })
o.window("com.mitchellh.ghostty", { scroll_touchpad = 0.2 })
