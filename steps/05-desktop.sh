#!/usr/bin/env bash
# Step: desktop defaults that must exist before the theme is applied.
#
# New Omarchy installs ship Folio as the file manager and Foot as the terminal.
# This setup uses Nautilus with Yaru icons whose colour follows the active
# Omarchy theme, and lets Omarchy's default-terminal launcher pick Foot (or
# whatever xdg-terminals.list names first). Folio and Nautilus both own
# org.freedesktop.FileManager1.service, so Folio is removed before Nautilus is
# installed.
#
# This step runs before 10-hypr and 20-theme on purpose:
#   * the dock is turned off here so the shell never shows it during the
#     install or at the first login after it;
#   * the Nautilus launch wrappers must be in /usr/local/bin before 10-hypr
#     puts that directory first on PATH;
#   * the Yaru icon hook and its helper must be installed before 20-theme runs
#     omarchy-theme-set, which otherwise resets the icon theme to Adwaita;
#   * hyprpaper must be installed before 30-modes enables the cloned
#     ghost.background plugin, which starts it.
#
# sudo: required
set -Eeuo pipefail

# shellcheck source=../lib/common.sh
source "${BACKUP_DIR:?BACKUP_DIR is not set}/lib/common.sh"

APPS_DIR="$BACKUP_DIR/apps"
ICONS_SRC="$BACKUP_DIR/local/bin/omarchy-yaru-icons"
ICONS_DEST="$HOME/.local/bin/omarchy-yaru-icons"
HOOK_SRC="$BACKUP_DIR/config/omarchy/hooks/theme-set.d/20-yaru-icons"
HOOK_DEST="$HOME/.config/omarchy/hooks/theme-set.d/20-yaru-icons"
LEGACY_HOOK="$HOME/.config/omarchy/hooks/theme-set.d/20-yaru-purple"

step "Desktop defaults (dock, file manager, terminal, wallpaper renderer)"

# 1. Turn the dock off before anything else. omarchy-dock edits
#    ~/.config/omarchy/shell.json and asks a running shell to reload it, so the
#    setting is already in place for every later step and for the next login.
#    OMARCHY_PATH is set in a logged-in session but not in a bare TTY, and
#    omarchy-shell-config (sourced by omarchy-dock) requires it.
export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
#    omarchy-dock also tries to un-minimize windows, and hyprctl prints
#    "HYPRLAND_INSTANCE_SIGNATURE not set" to stdout when no Hyprland is
#    running; that makes its jq helper complain. It is harmless, so keep the
#    stderr quiet and never abort the install over the dock.
if command -v omarchy-dock >/dev/null 2>&1; then
  run omarchy-dock visibility off 2>/dev/null || warn "Could not disable the dock; continuing"
else
  warn "omarchy-dock not found; dock visibility left unchanged"
fi

# 2. Folio and Nautilus cannot coexist: both ship the same
#    org.freedesktop.FileManager1.service file.
if pacman -Qq 2>/dev/null | grep -Fx -- folio >/dev/null; then
  info "Removing folio (conflicts with nautilus)..."
  sudo_run pacman -R --noconfirm folio
fi

# 3. Nautilus and its theme-matched Yaru icons, Foot (the Omarchy default
#    terminal), and hyprpaper (used by ghost.background).
info "Installing nautilus, yaru icons, foot, hyprpaper..."
sudo_run pacman -S --needed --noconfirm \
  nautilus yaru-icon-theme foot hyprpaper

#    The "Open in Terminal" extension (nautilus-open-any-terminal) is an AUR
#    package that pulls python-nautilus; the official repos do not carry it, so
#    pacman -S would fail with "target not found". Install it with yay, the same
#    way 40-packages installs AUR packages. It is also in packages/aur.txt so a
#    later rerun keeps it present.
if pacman -Qq 2>/dev/null | grep -Fx -- nautilus-open-any-terminal >/dev/null; then
  info "nautilus-open-any-terminal already installed"
else
  info "Installing nautilus-open-any-terminal from the AUR..."
  if (( ! DRY_RUN )); then
    require_cmd yay
  fi
  run yay -S --needed --noconfirm nautilus-open-any-terminal
fi

# 4. Omarchy's menu and launchers call omarchy-launch-files{,-cwd}, which
#    hardcode folio. Put Nautilus wrappers in /usr/local/bin; 10-hypr puts
#    that directory ahead of $OMARCHY_PATH/bin on PATH. The wrappers are
#    tracked in launchers/nautilus/ so fixes (such as --new-window) do not
#    depend on the downloadable apps payload; fall back to that payload for
#    older checkouts.
install_launcher_override() {
  local name=$1 dest="/usr/local/bin/$1"
  local src="$BACKUP_DIR/launchers/nautilus/$1"
  [[ -f $src ]] || src="$APPS_DIR/nautilus/$1"
  [[ -f $src ]] || die "Missing nautilus launcher payload: $src"

  if [[ -e $dest || -L $dest ]]; then
    run sudo mkdir -p "$SAFETY_DIR/usr/local/bin"
    run sudo cp -a -- "$dest" "$SAFETY_DIR/usr/local/bin/"
  fi

  run sudo install -m 755 -- "$src" "$dest"
}

install_launcher_override omarchy-launch-files
install_launcher_override omarchy-launch-files-cwd

# 5. Make Nautilus the default handler for directories.
run xdg-mime default org.gnome.Nautilus.desktop inode/directory

# 6. Install the icon helper and the theme-set hook now, so 20-theme cannot
#    leave the icons on Adwaita. 30-modes installs the same files again
#    (identical content).
if [[ -f $HOOK_SRC ]]; then
  install_file "$ICONS_SRC" "$ICONS_DEST"
  run chmod +x "$ICONS_DEST"
  # Drop the purple-only hook from older backups; it would override the
  # theme-matched choice on the next theme switch.
  if [[ -e $LEGACY_HOOK ]]; then
    backup_existing "$LEGACY_HOOK"
    run rm -f -- "$LEGACY_HOOK"
  fi
  install_file "$HOOK_SRC" "$HOOK_DEST"
  run chmod +x "$HOOK_DEST"
else
  warn "Missing Yaru theme hook: $HOOK_SRC"
fi

# 7. Apply the icon theme and the terminal choice to the running session.
#    These need a session bus; from a TTY the hook applies them at login.
if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then
  # The hook and the helper pick the Yaru colour that matches the theme
  # (Catppuccin mauve, Gruvbox green, Nord blue, and so on).
  run "$ICONS_DEST" || warn "Could not apply Yaru icons now; the hook retries at the next theme switch"
  # nautilus-open-any-terminal adds "Open in Terminal" (Ctrl+Alt+T); use the
  # default terminal rather than its gnome-terminal default.
  run gsettings set com.github.stunkymonkey.nautilus-open-any-terminal terminal foot
  run nautilus -q 2>/dev/null || true
else
  info "No session bus; theme-matched Yaru icons and the Nautilus terminal choice apply at login"
fi

ok "Nautilus is the default file manager; Foot is the default terminal"
