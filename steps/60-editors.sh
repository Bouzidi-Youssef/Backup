#!/usr/bin/env bash
# Step: install editors and restore editor settings + installed themes.

# shellcheck source=../lib/common.sh
source "${BACKUP_DIR:?BACKUP_DIR is not set}/lib/common.sh"

EDITORS_DIR="$BACKUP_DIR/editors"
[[ -d $EDITORS_DIR ]] || die "Missing editors payload: $EDITORS_DIR"

step "Editors"

# --- Sublime Text ----------------------------------------------------------
if [[ -d "$EDITORS_DIR/sublime/Packages" ]]; then
  info "Restoring Sublime Text settings and installed themes..."
  install_tree "$EDITORS_DIR/sublime/Packages" "$HOME/.config/sublime-text/Packages"
  ok "Sublime Text settings/themes restored"
else
  warn "Sublime Text payload missing; skipping"
fi

# --- VS Code ----------------------------------------------------------------
if [[ -f "$EDITORS_DIR/vscode/settings.json" ]]; then
  info "Restoring VS Code settings..."
  install_file "$EDITORS_DIR/vscode/settings.json" "$HOME/.config/Code/User/settings.json"
  if [[ -f "$EDITORS_DIR/vscode/keybindings.json" ]]; then
    install_file "$EDITORS_DIR/vscode/keybindings.json" "$HOME/.config/Code/User/keybindings.json"
  fi
  ok "VS Code settings restored"
else
  warn "VS Code settings payload missing; skipping"
fi

# Don't ship the 1.4 GB extensions tree. Ship a list and install from the
# marketplace with `code --install-extension`.
if [[ -f "$EDITORS_DIR/vscode/extensions.txt" ]]; then
  if command -v code >/dev/null 2>&1; then
    info "Installing VS Code extensions from extensions.txt..."
    while IFS= read -r ext || [[ -n $ext ]]; do
      [[ -z $ext || $ext == \#* ]] && continue
      run code --install-extension "$ext"
    done < "$EDITORS_DIR/vscode/extensions.txt"
    ok "VS Code extensions installed"
  else
    warn "code not found; install VS Code first, then re-run step 60"
  fi
else
  warn "VS Code extensions list missing; skipping"
fi

if [[ -d "$EDITORS_DIR/vscode/snippets" ]]; then
  install_tree "$EDITORS_DIR/vscode/snippets" "$HOME/.config/Code/User/snippets"
fi

if (( ! DRY_RUN )); then
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
fi

info "Editors are installed via the packages/apps steps; settings and themes are restored here."
