#!/bin/bash
# Omarchy mode — post-activate (fast, fade, no black flash)
set -e
# 1. Launch Omarchy first (overlap, no black) if not running
if ! pgrep -f "quickshell.*omarchy/shell" >/dev/null 2>&1 && ! pgrep -f "omarchy-launch-shell" >/dev/null 2>&1; then
  uwsm-app -- omarchy-launch-shell &
  for _ in {1..20}; do
    if hyprctl layers 2>/dev/null | grep -q "omarchy-bar"; then
      break
    fi
    sleep 0.1
  done
fi
rm -f ~/.local/state/omarchy/toggles/bar-off 2>/dev/null || true
# 2. Kill Caelestia and end4 (specific, not generic)
pkill -f "qs -c caelestia" 2>/dev/null || true
pkill -f "qs -p ~/Downloads/shell" 2>/dev/null || true
pkill -f caelestia-shell 2>/dev/null || true
pkill -f "qs.*ii" 2>/dev/null || true
pkill -f "qs.*zenities" 2>/dev/null || true
pkill -f "quickshell.*dots-hyprland" 2>/dev/null || true
sleep 0.1
# Kill Zenities leftovers
killall eww 2>/dev/null || true
killall rofi 2>/dev/null || true
# hyprpaper renders wallpapers (see the cloned ghost.background plugin); do not kill it.
pkill -f "eww.*bar" 2>/dev/null || true
pkill -f fullscreen-watch.sh 2>/dev/null || true
# Background handling (no swaybg needed)
OMARCHY_BG_SAVE="$HOME/.local/state/omarchy/omarchy-background"
if [[ -f $OMARCHY_BG_SAVE ]]; then
  OLD_BG=$(cat "$OMARCHY_BG_SAVE")
  if [[ -f $OLD_BG ]]; then
    rm -f "$HOME/.config/omarchy/current/background"
    ln -sf "$OLD_BG" "$HOME/.config/omarchy/current/background"
  fi
  rm -f "$OMARCHY_BG_SAVE"
fi
# Restore colors fast (no heavy template regen)
THEME_NAME=$(cat ~/.local/state/omarchy/current/theme.name 2>/dev/null || cat ~/.config/omarchy/current/theme.name 2>/dev/null)
if [[ -n $THEME_NAME ]]; then
  for bak in ~/.local/state/omarchy/current/theme/foot.ini.omarchy-bak ~/.local/state/omarchy/current/theme/kitty.conf.omarchy-bak; do
    if [[ -f $bak ]]; then cp -f "$bak" "${bak%.omarchy-bak}" 2>/dev/null; rm -f "$bak" 2>/dev/null; fi
  done
  if [[ -f ~/.config/kitty/kitty-colors.conf.omarchy-bak ]]; then rm -f ~/.config/kitty/kitty-colors.conf.omarchy-bak 2>/dev/null; fi
  omarchy-theme-set-gnome 2>/dev/null &
  # omarchy-theme-set-gnome resets GTK icons to Adwaita; restore the
  # theme-matched Yaru set after it.
  (sleep 0.5; "$HOME/.local/bin/omarchy-yaru-icons" 2>/dev/null || true) &
  (sleep 0.2; nautilus -q 2>/dev/null || true) &
  (omarchy-restart-terminal 2>/dev/null; pkill -USR1 foot 2>/dev/null || true) &
  (omarchy-restart-btop 2>/dev/null) &
fi
# Rebuild Kitty's palette from Alacritty.
~/.local/bin/kitty-theme-sync || true
if [[ -L ~/.config/omarchy/current/background && ! -e ~/.config/omarchy/current/background ]]; then
  rm -f ~/.config/omarchy/current/background
  ln -sf ~/.local/state/omarchy/current/background ~/.config/omarchy/current/background 2>/dev/null || true
fi
# Restore hyprlock/hypridle for Omarchy
if [[ -f ~/.config/hypr/hyprlock.conf.omarchy-bak ]]; then
  mv -f ~/.config/hypr/hyprlock.conf.omarchy-bak ~/.config/hypr/hyprlock.conf 2>/dev/null || true
else
  # Fallback: regenerate Omarchy hyprlock.conf
  cat > ~/.config/hypr/hyprlock.conf <<'HYPRLOCK_EOF'
source = ~/.local/state/omarchy/current/theme/hyprlock.conf
general {
    ignore_empty_input = true
}
background {
    monitor =
    color = $color
    path = ~/.config/omarchy/current/background
    blur_passes = 3
}
animations {
    enabled = false
}
input-field {
    monitor =
    size = 650, 100
    position = 0, 0
    halign = center
    valign = center
    inner_color = $inner_color
    outer_color = $outer_color
    outline_thickness = 4
    font_family = JetBrainsMono Nerd Font
    font_color = $font_color
}
HYPRLOCK_EOF
fi
if [[ -f ~/.config/hypr/hypridle.conf.omarchy-bak ]]; then
  mv -f ~/.config/hypr/hypridle.conf.omarchy-bak ~/.config/hypr/hypridle.conf 2>/dev/null || true
fi
pkill hypridle 2>/dev/null || true
# Fix hyprlock.conf for Omarchy (was pointing to non-existent ~/.config/omarchy/current/theme/hyprlock.conf)
if [[ -f ~/.local/state/omarchy/current/theme/hyprlock.conf ]]; then
  mkdir -p ~/.config/hypr
  cat > ~/.config/hypr/hyprlock.conf <<'HYPRLOCK_EOF'
source = ~/.local/state/omarchy/current/theme/hyprlock.conf
general {
    ignore_empty_input = true
}
background {
    monitor =
    color = $color
    path = ~/.config/omarchy/current/background
    blur_passes = 3
}
animations {
    enabled = false
}
input-field {
    monitor =
    size = 650, 100
    position = 0, 0
    halign = center
    valign = center
    inner_color = $inner_color
    outer_color = $outer_color
    outline_thickness = 4
    font_family = JetBrainsMono Nerd Font
    font_color = $font_color
}
HYPRLOCK_EOF
fi
# Heavy nvim restore (async if needed)
(
  NVIM_BACKUP=$(ls -td ~/.config/.backup/omarchy/*/nvim 2>/dev/null | head -1)
  if [[ -n $NVIM_BACKUP && -d $NVIM_BACKUP ]]; then rm -rf ~/.config/nvim; cp -r "$NVIM_BACKUP" ~/.config/nvim; fi
  rm -f ~/.config/eww/colors.scss 2>/dev/null
  rm -f ~/.config/rofi/rofi-dark-colors.rasi 2>/dev/null
) &
