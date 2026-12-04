#!/bin/bash
# end4 mode — post-activate: full takeover (illogical-impulse)
set -e
echo "[end4] Activating full takeover…"

# dots-hyprland files vendored with this mode (no ~/Downloads dependency).
END4_DOTS="$HOME/.config/omarchy/modes/end4/dots/hypr"

# 1. Launch end4 shell first (overlap, no black) — check existing
if ! pgrep -f "qs.*ii" >/dev/null 2>&1 && ! pgrep -f "quickshell.*ii" >/dev/null 2>&1; then
  # Prefer installed config at ~/.config/quickshell/ii, else use clone directly
  if [[ -d ~/.config/quickshell/ii ]]; then
    uwsm-app -- qs -c ii -n -d 2>/dev/null &
  else
    echo "[end4] ERROR: illogical-impulse quickshell not found in ~/.config/quickshell/ii" >&2
  fi
  # Wait for end4 layers (quickshell namespace)
  for _ in {1..30}; do
    if hyprctl layers 2>/dev/null | grep -q "quickshell"; then
      break
    fi
    sleep 0.1
  done
fi

# 2. Kill Omarchy/Caelestia shells (specific)
pkill -f omarchy-launch-shell 2>/dev/null || true
pkill -f "quickshell.*omarchy/shell" 2>/dev/null || true
pkill -f "qs -c caelestia" 2>/dev/null || true
pkill -f "qs.*zenities" 2>/dev/null || true
pkill -f caelestia-shell 2>/dev/null || true
sleep 0.15
pkill swaybg 2>/dev/null || true
pkill hyprpaper 2>/dev/null || true
pkill eww 2>/dev/null || true
killall eww 2>/dev/null || true
# Disable night light auto-activation (was light.night.automatic:true 19:00-06:30)
pkill hyprsunset 2>/dev/null || true
# Ensure end4 config has automatic:false (already set) — force reload by touching config
touch ~/.config/illogical-impulse/config.json 2>/dev/null || true

# 3. Icon theme — keep the Yaru purple set in every mode and both light/dark
#    schemes (Nautilus reads this global key). Yaru-purple-dark is the dark
#    variant; Yaru-purple is the light one.
case $(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null) in
  "'prefer-dark'") yaru_icons=Yaru-purple-dark ;;
  *) yaru_icons=Yaru-purple ;;
esac
gsettings set org.gnome.desktop.interface icon-theme "$yaru_icons" 2>/dev/null || true
gsettings set org.gnome.desktop.interface gtk-theme "Adwaita-dark" 2>/dev/null || true
nautilus -q 2>/dev/null || true

# 4. Fix hyprlock/hypridle.conf for end4 (Omarchy's points to Omarchy theme, end4 uses quickshell:lock)
mkdir -p ~/.config/hypr/hyprlock
cp -f "$END4_DOTS/hyprlock.conf" ~/.config/hypr/hyprlock.conf 2>/dev/null || true
cp -rf "$END4_DOTS/hyprlock/." ~/.config/hypr/hyprlock/ 2>/dev/null || true
# Backup and replace hypridle.conf for end4
if [[ -f ~/.config/hypr/hypridle.conf ]]; then
  cp -f ~/.config/hypr/hypridle.conf ~/.config/hypr/hypridle.conf.omarchy-bak 2>/dev/null || true
fi
cp -f "$END4_DOTS/hypridle.conf" ~/.config/hypr/hypridle.conf 2>/dev/null || true
# Restart hypridle to pick up new lock_cmd
pkill hypridle 2>/dev/null || true
sleep 0.2
hypridle 2>/dev/null &

# Keep Kitty's palette in sync with Alacritty.
~/.local/bin/kitty-theme-sync || true

echo "[end4] Post-activate done. Layers:"
hyprctl layers 2>&1 | grep -E "namespace|quickshell|omarchy|caelestia|ii" | head -n 20
