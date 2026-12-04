#!/usr/bin/env bash
# Step: install the packages the Caelestia and end4 modes need.
#
# Omarchy ships a lot, but neither shell is part of its base install:
#   * Caelestia: caelestia-cli + a locally built caelestia-shell and their
#     Qt/Python/font deps.
#   * end4: quickshell, its Qt modules, fonts, screenshot/audio helpers.
#   * your own scripts: mpvpaper for end4's video wallpaper path, wallpaperctl
#     via pipx, and the apps your restored keybinds launch (alacritty, firefox, code).
#   * Wine and winetricks for the Casio emulator and other Windows apps.
#
# caelestia-shell is deliberately not installed from the AUR as-is: its
# PKGBUILD depends on quickshell-git, which conflicts with Omarchy's
# `quickshell`. This step builds the same AUR package with that one dependency
# rewritten, then keeps caelestia-shell out of normal upgrades so `omarchy
# update` / `yay -Sua` cannot pull quickshell-git back in.
#
# Package lists live in ../packages/{repo,aur,pipx}.txt.
# sudo: required
set -Eeuo pipefail

# shellcheck source=../lib/common.sh
source "${BACKUP_DIR:?BACKUP_DIR is not set}/lib/common.sh"

PKG_DIR="$BACKUP_DIR/packages"
REPO_FILE="$PKG_DIR/repo.txt"
AUR_FILE="$PKG_DIR/aur.txt"
PIPX_FILE="$PKG_DIR/pipx.txt"

step "Packages"

for file in "$REPO_FILE" "$AUR_FILE" "$PIPX_FILE"; do
  [[ -f $file ]] || die "Missing package list: $file"
done

read_list() {
  grep -vE '^[[:space:]]*(#|$)' "$1" | sed -E 's/[[:space:]]+$//'
}

mapfile -t REPO_PKGS < <(read_list "$REPO_FILE")
mapfile -t AUR_PKGS < <(read_list "$AUR_FILE")
mapfile -t PIPX_PKGS < <(read_list "$PIPX_FILE")

(( ${#REPO_PKGS[@]} )) || die "No repository packages listed in $REPO_FILE"

# --- quickshell / caelestia-shell -------------------------------------------
# Omarchy's `quickshell` and the AUR's `quickshell-git` are mutually exclusive.
# Caelestia works with Omarchy's git build of quickshell, so keep that one and
# give Caelestia a caelestia-shell package that asks for it by name.

ensure_quickshell() {
  if pacman -Qq | grep -Fx -- quickshell >/dev/null; then
    return 0
  fi

  if pacman -Qq | grep -Fx -- quickshell-git >/dev/null; then
    warn "Replacing quickshell-git with Omarchy's quickshell."
    local remove=()
    if pacman -Qq | grep -Fx -- caelestia-shell >/dev/null; then
      remove+=(caelestia-shell)
    fi
    if pacman -Qq | grep -Fx -- caelestia-shell-debug >/dev/null; then
      remove+=(caelestia-shell-debug)
    fi
    if (( ${#remove[@]} )); then
      sudo_run pacman -R --noconfirm "${remove[@]}"
    fi
    sudo_run pacman -Rdd --noconfirm quickshell-git
  fi

  sudo_run pacman -S --needed --noconfirm quickshell
}

# IgnorePkg only affects upgrades, so `makepkg -si` can still install the
# locally built package. The manual updater in ~/.local/bin rebuilds it.
#
# pacman only reads IgnorePkg inside [options]. Appending the directive to the
# end of the file drops it into the last repository section, where pacman
# warns "directive 'IgnorePkg' in section 'multilib' not recognized" and
# ignores it. Rewrite section-aware instead: extend an existing IgnorePkg in
# [options], otherwise insert one right after the [options] header, and drop
# stray copies that ended up in a repository section.
ensure_pacman_ignore() {
  local pkg=$1
  local conf=/etc/pacman.conf

  if pacman-conf IgnorePkg 2>/dev/null | tr ' ' '\n' | grep -Fx -- "$pkg" >/dev/null; then
    info "$pkg already in IgnorePkg"
    return 0
  fi

  if (( DRY_RUN )); then
    printf '%s[dry-run]%s add %s to IgnorePkg in %s\n' "$C_DIM" "$C_RESET" "$pkg" "$conf"
    return 0
  fi

  run sudo mkdir -p "$SAFETY_DIR/etc"
  run sudo cp -a -- "$conf" "$SAFETY_DIR/etc/pacman.conf"

  local tmp
  tmp=$(mktemp)
  awk -v pkg="$pkg" '
    { line[NR] = $0 }
    END {
      opts = 0
      for (i = 1; i <= NR; i++)
        if (line[i] ~ /^[[:space:]]*\[options\][[:space:]]*$/) { opts = i; break }
      if (!opts) {
        print "no [options] section in pacman.conf" > "/dev/stderr"
        exit 2
      }

      last = NR
      for (i = opts + 1; i <= NR; i++)
        if (line[i] ~ /^[[:space:]]*\[/) { last = i - 1; break }

      found = 0
      for (i = opts + 1; i <= last; i++) {
        if (line[i] !~ /^[[:space:]]*IgnorePkg[[:space:]]*=/) continue
        found = 1
        n = split(substr(line[i], index(line[i], "=") + 1), values, /[[:space:]]+/)
        seen = 0
        for (j = 1; j <= n; j++)
          if (values[j] == pkg) seen = 1
        if (!seen) line[i] = line[i] " " pkg
      }

      for (i = 1; i <= NR; i++)
        if ((i < opts || i > last) && line[i] ~ /^[[:space:]]*IgnorePkg[[:space:]]*=/)
          line[i] = ""

      for (i = 1; i <= NR; i++) {
        print line[i]
        if (!found && i == opts) print "IgnorePkg = " pkg
      }
    }
  ' "$conf" >"$tmp"
  run sudo install -m 644 -- "$tmp" "$conf"
  rm -f -- "$tmp"
  ok "$pkg added to IgnorePkg"
}

install_caelestia_shell() {
  local build_dir="${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-shell-build"
  local aur_url="https://aur.archlinux.org/caelestia-shell.git"

  # Already built against quickshell? Then there is nothing to do.
  if pacman -Qq | grep -Fx -- caelestia-shell >/dev/null &&
    ! pacman -Qi caelestia-shell | grep -F 'quickshell-git' >/dev/null; then
    info "caelestia-shell is already built against quickshell"
    return 0
  fi

  info "Building caelestia-shell against quickshell (patched AUR PKGBUILD)..."
  if (( DRY_RUN )); then
    printf '%s[dry-run]%s clone %s, rewrite quickshell-git -> quickshell, run makepkg -si\n' \
      "$C_DIM" "$C_RESET" "$aur_url"
    return 0
  fi

  require_cmd git
  require_cmd makepkg
  require_cmd qs

  rm -rf -- "$build_dir"
  git clone --depth 1 "$aur_url" "$build_dir"
  sed -i "s/'quickshell-git'/'quickshell'/" "$build_dir/PKGBUILD"
  if grep -q 'quickshell-git' "$build_dir/PKGBUILD"; then
    die "caelestia-shell's PKGBUILD still depends on quickshell-git; its format changed."
  fi

  ( cd "$build_dir" && makepkg -si --noconfirm )
  ok "caelestia-shell installed against quickshell"
}

ensure_quickshell
ensure_pacman_ignore caelestia-shell

# Folio removal and Nautilus installation happen in 05-desktop, before the
# theme is applied. Both own org.freedesktop.FileManager1.service, so the
# packages cannot be installed together; 05-desktop removes folio first.
# The repo package list still names nautilus, so a rerun keeps it present.

info "Installing ${#REPO_PKGS[@]} repository packages..."
sudo_run pacman -S --needed --noconfirm "${REPO_PKGS[@]}"
ok "Repository packages installed"

# Dolphin (end4's own file manager) may claim inode/directory when it lands.
# Nautilus stays the default handler used by SUPER+SHIFT+F and
# omarchy-launch-files, so re-assert it after the package step.
run xdg-mime default org.gnome.Nautilus.desktop inode/directory

if (( ${#AUR_PKGS[@]} )); then
  if (( ! DRY_RUN )); then
    require_cmd yay
  fi
  info "Installing ${#AUR_PKGS[@]} AUR packages with yay..."
  run yay -S --needed --noconfirm \
    --answerclean None --answerdiff None --answeredit None \
    "${AUR_PKGS[@]}"
  ok "AUR packages installed"
fi

install_caelestia_shell

if (( ${#PIPX_PKGS[@]} )); then
  if (( ! DRY_RUN )); then
    require_cmd pipx
  fi
  for spec in "${PIPX_PKGS[@]}"; do
    # Specs may be a bare name or a VCS URL (git+https://...). The command
    # pipx installs is the last path segment without a .git suffix.
    name=${spec##*/}
    name=${name%.git}
    if pipx list --short 2>/dev/null | grep -E "^${name} " >/dev/null; then
      info "$name already installed"
    else
      run pipx install "$spec"
    fi
  done
  ok "pipx tools installed"
fi

# A missing command here is not fatal (some packages may be unavailable on a
# given mirror), but say so loudly instead of leaving a silently broken mode.
if (( ! DRY_RUN )); then
  for cmd in qs caelestia mpvpaper wallpaperctl wine winetricks alacritty nautilus dolphin foot hyprpaper; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      warn "Expected command still missing: $cmd"
    fi
  done
fi

info "Log out and back in after the full restore so the new shell binaries are picked up."
