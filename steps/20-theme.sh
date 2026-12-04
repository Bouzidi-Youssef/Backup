#!/usr/bin/env bash
# Step: install the catppuccin-dark theme and its wallpaper store.
#
# The wallpapers are stored exactly once, in ~/Wallpapers. The theme and every
# other consumer point at that directory through symlinks, so there is a single
# set of real files to back up, update or move.
set -Eeuo pipefail

# shellcheck source=../lib/common.sh
source "${BACKUP_DIR:?BACKUP_DIR is not set}/lib/common.sh"

THEME=catppuccin-dark
THEME_SRC="$BACKUP_DIR/themes/$THEME"
WALLPAPER_SRC="$BACKUP_DIR/wallpapers"
THEME_DEST="$HOME/.config/omarchy/themes/$THEME"
WALLPAPER_STORE="$HOME/Wallpapers"
USER_BACKGROUNDS="$HOME/.config/omarchy/backgrounds/$THEME"

step "Theme: $THEME"

[[ -d $THEME_SRC ]] || die "Missing backup theme: $THEME_SRC"

# Wallpapers come from $BACKUP_DIR/wallpapers, which install.sh populates by
# extracting wallpapers.zip (or WALLPAPER_ZIP / WALLPAPER_ZIP_URL) before any
# step runs. Accept a zip source in dry-run as proof it is available.
WALLPAPER_REPO_ZIP="$BACKUP_DIR/wallpapers.zip"
wallpapers_ready=0
if [[ -d $WALLPAPER_SRC ]] && [[ -n $(find "$WALLPAPER_SRC" -mindepth 1 -print -quit 2>/dev/null) ]]; then
  wallpapers_ready=1
elif [[ -f $WALLPAPER_REPO_ZIP ]] || [[ -n ${WALLPAPER_ZIP:-} ]] || [[ -n ${WALLPAPER_ZIP_URL:-} ]]; then
  wallpapers_ready=0
fi
if (( ! wallpapers_ready )); then
  if (( DRY_RUN )) && [[ -f $WALLPAPER_REPO_ZIP || -n ${WALLPAPER_ZIP:-} || -n ${WALLPAPER_ZIP_URL:-} ]]; then
    :
  else
    die "Missing backup wallpapers: $WALLPAPER_SRC"
  fi
fi

# link_store <path>: make <path> a symlink to the canonical wallpaper store.
link_store() {
  local link=$1

  run mkdir -p "$(dirname "$link")"

  if [[ -L $link ]]; then
    [[ $(readlink -- "$link") == "$WALLPAPER_STORE" ]] && return 0
    backup_existing "$link"
    run rm -f -- "$link"
  elif [[ -e $link ]]; then
    # A real directory here would duplicate the store, so fold it in first.
    if [[ -d $link ]]; then
      run cp -an -- "$link/." "$WALLPAPER_STORE/"
    fi
    backup_existing "$link"
    run rm -rf -- "$link"
  fi

  run ln -s -- "$WALLPAPER_STORE" "$link"
}

# 1. The canonical store: real files, one copy.
if (( wallpapers_ready )); then
  install_tree "$WALLPAPER_SRC" "$WALLPAPER_STORE"
elif (( DRY_RUN )); then
  printf '%s[dry-run]%s extract wallpaper zip -> %s\n' "$C_DIM" "$C_RESET" "$WALLPAPER_STORE"
else
  die "Missing backup wallpapers: $WALLPAPER_SRC"
fi
ok "Wallpapers installed in $WALLPAPER_STORE"

# 2. Theme files. The backup has no backgrounds directory on purpose.
install_tree "$THEME_SRC" "$THEME_DEST"
ok "Theme files installed in $THEME_DEST"

# 3. Point Omarchy's per-theme background lookup at the store.
link_store "$USER_BACKGROUNDS"

# 4. Keep the convenient ~/Pictures path pointing at the same store.
link_store "$HOME/Pictures/Wallpapers"

ok "Wallpaper store linked for Omarchy, Caelestia and end4"

# 5. Apply the theme.
if command -v omarchy-theme-set >/dev/null 2>&1; then
  if (( DRY_RUN )); then
    run omarchy-theme-set "$THEME"
  elif hyprctl -j monitors >/dev/null 2>&1; then
    omarchy-theme-set "$THEME"
    ok "Theme applied"
  else
    # No graphical session yet (running from a TTY): stage it headlessly.
    OMARCHY_THEME_HEADLESS=1 omarchy-theme-set "$THEME"
    ok "Theme staged; it will be active at login"
  fi
else
  warn "omarchy-theme-set not found; files are in place but the theme was not applied"
fi

# 6. Pin the theme's wallpaper. The theme's backgrounds directory is a symlink
#    into ~/Wallpapers, so the skeleton is already present; omarchy-theme-set
#    may otherwise leave a different one active.
SKELETON="$WALLPAPER_STORE/a_black_and_white_image_of_a_skeleton_sitting_on_a_pile_of_balls.jpeg"
BACKGROUND_LINK="$HOME/.local/state/omarchy/current/background"
if [[ -f $SKELETON ]]; then
  if command -v omarchy-theme-bg-set >/dev/null 2>&1 && hyprctl -j monitors >/dev/null 2>&1; then
    run omarchy-theme-bg-set "$SKELETON"
    (( DRY_RUN )) || ok "Wallpaper set to $(basename "$SKELETON")"
  else
    run mkdir -p "$(dirname "$BACKGROUND_LINK")"
    run ln -nsf -- "$SKELETON" "$BACKGROUND_LINK"
    (( DRY_RUN )) || ok "Wallpaper linked to $(basename "$SKELETON") (headless)"
  fi
else
  warn "Skeleton wallpaper missing: $SKELETON"
fi
