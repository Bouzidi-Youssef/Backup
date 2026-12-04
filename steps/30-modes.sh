#!/usr/bin/env bash
# Step: restore the desktop modes and the shells they launch.
#
# Modes live in ~/.config/omarchy/modes/<name>/ and are switched by
# omarchy-mode-set, which repoints ~/.config/hypr/mode.{conf,lua}.
# zenities is deliberately not backed up.
set -Eeuo pipefail

# shellcheck source=../lib/common.sh
source "${BACKUP_DIR:?BACKUP_DIR is not set}/lib/common.sh"

CONFIG="$HOME/.config"
OMARCHY_SRC="$BACKUP_DIR/config/omarchy"
CAELESTIA_SRC="$BACKUP_DIR/config/caelestia"
QUICKSHELL_SRC="$BACKUP_DIR/config/quickshell"
ILLOGICAL_SRC="$BACKUP_DIR/config/illogical-impulse"
BIN_SRC="$BACKUP_DIR/local/bin"
BIN_DEST="$HOME/.local/bin"
MODE_FILE="$HOME/.local/state/omarchy/mode"

step "Desktop modes"

for dir in "$OMARCHY_SRC" "$CAELESTIA_SRC" "$QUICKSHELL_SRC" "$ILLOGICAL_SRC" "$BIN_SRC"; do
  [[ -d $dir ]] || die "Missing backup directory: $dir"
done

# 1. Omarchy user config: modes, bar layout, hooks, plugin, menu extensions.
install_tree "$OMARCHY_SRC" "$CONFIG/omarchy"
ok "Omarchy config installed"

# end4's vendored keybinds call ~/.config/hypr/hyprland/scripts/*, so put those
# where the dots expect them (next to Omarchy's own hyprland/env.conf).
END4_SCRIPTS="$CONFIG/omarchy/modes/end4/dots/hypr/hyprland/scripts"
if [[ -d $END4_SCRIPTS ]]; then
  install_tree "$END4_SCRIPTS" "$CONFIG/hypr/hyprland/scripts"
  if (( ! DRY_RUN )); then
    find "$CONFIG/hypr/hyprland/scripts" -type f -name '*.sh' -exec chmod +x {} +
  fi
fi

# 2. Caelestia's shell config.
install_tree "$CAELESTIA_SRC" "$CONFIG/caelestia"

# 3. end4: the illogical-impulse quickshell and its config. The config carries
#    absolute home paths (last wallpaper, video save dir, install manifest), so
#    render them for the current user instead of restoring the old username.
install_tree "$QUICKSHELL_SRC" "$CONFIG/quickshell"
install_tree "$ILLOGICAL_SRC" "$CONFIG/illogical-impulse"
render_home_file "$CONFIG/illogical-impulse/config.json"
render_home_file "$CONFIG/illogical-impulse/installed_listfile"
ok "Caelestia and end4 shells installed"

# 4. The mode toolchain and the scripts the mode/theme hooks call.
install_tree "$BIN_SRC" "$BIN_DEST"
if (( ! DRY_RUN )); then
  find "$BIN_DEST" -maxdepth 1 -type f \
    \( -name 'omarchy-*' -o -name 'caelestia*' -o -name 'kitty-theme-sync' \) \
    -exec chmod +x {} +
fi
ok "Mode scripts installed in $BIN_DEST"

# 5. Point Hyprland at the active mode, exactly like omarchy-mode-set does,
#    but without running the mode's post-activate takeover during install.
MODE=$(cat "$BACKUP_DIR/mode" 2>/dev/null || echo omarchy)
MODE_DIR="$CONFIG/omarchy/modes/$MODE"
[[ -d $MODE_DIR ]] || die "Backed-up active mode '$MODE' is missing from $MODE_DIR"

run ln -sfn "$MODE_DIR/hypr.conf" "$CONFIG/hypr/mode.conf"
if [[ -f $MODE_DIR/hypr.lua ]]; then
  run ln -sfn "$MODE_DIR/hypr.lua" "$CONFIG/hypr/mode.lua"
else
  run rm -f "$CONFIG/hypr/mode.lua"
fi

run mkdir -p "$(dirname "$MODE_FILE")"
if (( DRY_RUN )); then
  printf '%s[dry-run]%s write %s: %s\n' "$C_DIM" "$C_RESET" "$MODE_FILE" "$MODE"
else
  printf '%s\n' "$MODE" > "$MODE_FILE"
fi

ok "Modes available: $(find "$BACKUP_DIR/config/omarchy/modes" -mindepth 1 -maxdepth 1 -type d -printf '%f ' | sed 's/ $//')"
ok "Active mode: $MODE"

# 5b. Enable the cloned background plugin. shell.json already names it, but a
#     running shell keeps plugin state in memory and writes it back on exit,
#     so use the IPC path when the shell is up. Restarting the shell then loads
#     the plugin code; hyprpaper itself was installed by 05-desktop.
if command -v omarchy-shell >/dev/null 2>&1 &&
  [[ $(omarchy-shell shell ping 2>/dev/null || true) == "ok" ]]; then
  run omarchy-shell shell rescanPlugins
  run omarchy plugin disable omarchy.background || true
  run omarchy plugin enable ghost.background || true
  run omarchy restart shell
  (( DRY_RUN )) || ok "Background plugin enabled (ghost.background)"
else
  info "No running shell; ghost.background loads from shell.json at next login"
fi

# 6. Apply the mode config to a running session, if there is one.
if command -v hyprctl >/dev/null 2>&1 && hyprctl -j monitors >/dev/null 2>&1; then
  run hyprctl reload
  (( DRY_RUN )) || ok "Hyprland reloaded"
else
  info "No running Hyprland session - modes are active at next login"
fi

info "Switch with SUPER+CTRL+M or the SUPER+numpad binds; post-activate runs on switch."
