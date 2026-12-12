#!/usr/bin/env bash
# Step: restore standalone applications and their menu entries.
#
#   * Aseprite       -> ~/.local/share/aseprite, ~/.local/bin/aseprite
#   * Casio fx-991ES -> ~/.wine/drive_c/Program Files (x86)/CASIO
#
# Nautilus and its launchers are set up earlier, in 05-desktop, so the file
# manager exists before the theme step.
#
# Desktop entries go to ~/.local/share/applications and icons to
# ~/.local/share/icons. Casio also needs two MFC DLLs and the CASIO registry
# keys, which are stored with the app payload.
#
# sudo: required
set -Eeuo pipefail

# shellcheck source=../lib/common.sh
source "${BACKUP_DIR:?BACKUP_DIR is not set}/lib/common.sh"

APPS_DIR="$BACKUP_DIR/apps"
[[ -d $APPS_DIR ]] || die "Missing app payload: $APPS_DIR"

step "Apps"

# --- Aseprite ---------------------------------------------------------------
if [[ -d "$APPS_DIR/aseprite/share/aseprite" ]]; then
  info "Installing Aseprite..."
  install_tree "$APPS_DIR/aseprite/share/aseprite" "$HOME/.local/share/aseprite"
  install_tree "$APPS_DIR/aseprite/bin" "$HOME/.local/bin"
  install_file "$APPS_DIR/aseprite/applications/aseprite.desktop" \
    "$HOME/.local/share/applications/aseprite.desktop"
  install_tree "$APPS_DIR/aseprite/icons/hicolor" "$HOME/.local/share/icons/hicolor"
  ok "Aseprite installed"
else
  warn "Aseprite payload missing; skipping"
fi

# --- Casio fx-991ES PLUS C --------------------------------------------------
if [[ -d "$APPS_DIR/casio/wine/drive_c/Program Files (x86)/CASIO" ]]; then
  if ! command -v wine >/dev/null 2>&1 && (( ! DRY_RUN )); then
    die "wine is not installed. Run './install.sh --only packages' first."
  fi

  info "Restoring Casio fx-991ES PLUS C Emulator..."
  if [[ ! -d "$HOME/.wine/drive_c" ]]; then
    info "Initializing a fresh Wine prefix at ~/.wine..."
    run env WINEPREFIX="$HOME/.wine" WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml=" \
      wineboot -u
  fi

  install_tree "$APPS_DIR/casio/wine/drive_c/Program Files (x86)/CASIO" \
    "$HOME/.wine/drive_c/Program Files (x86)/CASIO"

  # The emulator is a 32-bit MFC application. Wine ships msvcp100/msvcr100 but
  # not MFC, so provide the two MFC DLLs next to the 32-bit system DLLs.
  wine_arch_dir="$HOME/.wine/drive_c/windows/syswow64"
  [[ -d $wine_arch_dir ]] || wine_arch_dir="$HOME/.wine/drive_c/windows/system32"
  install_file "$APPS_DIR/casio/wine/syswow64/mfc100.dll" "$wine_arch_dir/mfc100.dll"
  install_file "$APPS_DIR/casio/wine/syswow64/mfc100u.dll" "$wine_arch_dir/mfc100u.dll"

  for reg in "$APPS_DIR"/casio/registry/*.reg; do
    [[ -f $reg ]] || continue
    run env WINEPREFIX="$HOME/.wine" WINEDEBUG=-all wine reg import "$reg"
  done

  install_file_home "$APPS_DIR/casio/applications/fx-991ES PLUS C Emulator.desktop" \
    "$HOME/.local/share/applications/fx-991ES PLUS C Emulator.desktop"
  install_tree "$APPS_DIR/casio/icons/hicolor" "$HOME/.local/share/icons/hicolor"
  ok "Casio emulator restored"
else
  warn "Casio payload missing; skipping"
fi

# --- Nautilus as the default file manager -----------------------------------
# Handled in 05-desktop, before the theme is applied: folio removal, the
# nautilus package, the theme-matched Yaru icon hook, and the
# omarchy-launch-files{,-cwd} wrappers all live there.

# --- Wallpaper cycling (SUPER+UP / SUPER+DOWN in the omarchy mode) ----------
# Omarchy 4.6's omarchy-theme-bg-next compares raw paths against
# theme/backgrounds + ~/.config/omarchy/backgrounds/<theme>, which here are
# symlinks into ~/Wallpapers while the active wallpaper points at the symlink
# target, so cycling always snaps back. Shadow it with a canonicalizing
# version in /usr/local/bin (which precedes omarchy's bin dir on PATH).
if [[ -d "$APPS_DIR/omarchy-theme-bg" ]]; then
  info "Installing wallpaper cycling fix..."
  run sudo install -m 755 "$APPS_DIR/omarchy-theme-bg/"* /usr/local/bin/
  ok "omarchy-theme-bg-next / omarchy-theme-bg-prev installed in /usr/local/bin"
else
  warn "omarchy-theme-bg payload missing; skipping"
fi

# --- Menu / icon caches -----------------------------------------------------
if (( ! DRY_RUN )); then
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
fi

info "Apps are available from the Omarchy Apps menu after the cache refresh."
