#!/bin/bash
# Caelestia mode — post-activate: full takeover (wallpaper/notifs/idle + bar)
# Optimized for fast, smooth transition (no black flash)
set -e
echo "[caelestia] Activating full takeover…"

# 1. Launch Caelestia first (overlap, so no black gap) — detect existing to avoid duplicate
if ! pgrep -f "qs -c caelestia" >/dev/null 2>&1 && ! pgrep -f "caelestia-shell" >/dev/null 2>&1; then
  if command -v caelestia-shell >/dev/null 2>&1; then
    uwsm-app -- caelestia-shell -d 2>/dev/null &
  elif command -v caelestia >/dev/null 2>&1 && caelestia shell -h >/dev/null 2>&1; then
    uwsm-app -- caelestia shell -d 2>/dev/null &
  elif [[ -d ~/.config/quickshell/caelestia ]]; then
    uwsm-app -- qs -c caelestia -n -d 2>/dev/null &
  elif [[ -d ~/Downloads/shell ]]; then
    uwsm-app -- qs -p ~/Downloads/shell -n -d 2>/dev/null &
  fi
  # Wait for Caelestia layers to appear (max 2s, poll every 0.1s)
  for _ in {1..20}; do
    if hyprctl layers 2>/dev/null | grep -q "caelestia-background"; then
      break
    fi
    sleep 0.1
  done
fi

# 2. Now kill Omarchy and end4 shells (bar + background) — specific
pkill -f omarchy-launch-shell 2>/dev/null || true
pkill -f "quickshell.*omarchy/shell" 2>/dev/null || true
pkill -f "qs.*ii" 2>/dev/null || true
pkill -f "qs.*zenities" 2>/dev/null || true
pkill -f "quickshell.*dots-hyprland" 2>/dev/null || true
sleep 0.15
pkill swaybg 2>/dev/null || true
pkill hyprpaper 2>/dev/null || true
pkill eww 2>/dev/null || true
killall eww 2>/dev/null || true
# 2.5 Close utilities/sidebar that may auto-open on pipewire initial sync (right side brightness/volume sliders) — retry 4x over 3s
( for i in 1 2 3 4 5 6; do sleep 0.7; for d in utilities dashboard sidebar osd; do v=$(qs -c caelestia ipc call drawers isOpen "$d" 2>/dev/null | tr -d '\n\r '); [ "$v" = "1" ] || [ "$v" = "true" ] && qs -c caelestia ipc call drawers toggle "$d" 2>/dev/null || true; done; done ) &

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

# 4. Sync foot to Caelestia's scheme; Kitty mirrors Alacritty.
if [[ -f ~/.local/state/caelestia/scheme.json ]]; then
  python3 - <<'PY' 2>/dev/null
import json, pathlib
p = pathlib.Path.home()/".local/state/caelestia/scheme.json"
try:
  j=json.loads(p.read_text())
  c=j.get("colours", j)
  bg=c.get("background","131317").lstrip("#")
  fg=c.get("onBackground",c.get("foreground","e5e1e7")).lstrip("#")
  term=[c.get(f"term{i}","") for i in range(16)]
  if not term[0]: term=["353434","ac73ff","44def5","ffdcf2","99aad8","b49fea","9dceff","e8d3de","ac9fa9","c093ff","89ecff","fff0f6","b5c1dd","c9b5f4","bae0ff","ffffff"]
  foot_path=pathlib.Path.home()/".local/state/omarchy/current/theme/foot.ini"
  foot_path.parent.mkdir(parents=True, exist_ok=True)
  bak=foot_path.with_suffix(".ini.omarchy-bak")
  if not bak.exists():
    try: bak.write_text(foot_path.read_text())
    except: pass
  foot_path.write_text(f"""[colors-dark]
foreground={fg}
background={bg}
selection-foreground={c.get("surfaceContainerHigh","2a292e").lstrip("#")}
selection-background={c.get("primary","c2c1ff").lstrip("#")}
cursor={bg} {fg}
regular0={term[0]}
regular1={term[1]}
regular2={term[2]}
regular3={term[3]}
regular4={term[4]}
regular5={term[5]}
regular6={term[6]}
regular7={term[7]}
bright0={term[8]}
bright1={term[9]}
bright2={term[10]}
bright3={term[11]}
bright4={term[12]}
bright5={term[13]}
bright6={term[14]}
bright7={term[15]}
""")
except Exception as e:
  print(f"terminal sync failed: {e}")
PY
  pkill -USR1 foot 2>/dev/null || true
fi

# Rebuild Kitty's palette for the active mode (full Caelestia palette).
~/.local/bin/kitty-theme-sync || true

echo "[caelestia] Post-activate done. Layers:"
hyprctl layers 2>&1 | grep -E "namespace|caelestia|omarchy" | head -n 20
