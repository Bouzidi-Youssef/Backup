#!/usr/bin/env bash
# Shared helpers for the Omarchy restore automator.
# Sourced by install.sh and by every step. Requires BACKUP_DIR to be set.

if [[ -t 1 ]]; then
  C_RESET=$'\e[0m'
  C_DIM=$'\e[2m'
  C_BOLD=$'\e[1m'
  C_RED=$'\e[31m'
  C_GREEN=$'\e[32m'
  C_YELLOW=$'\e[33m'
  C_BLUE=$'\e[34m'
else
  C_RESET= C_DIM= C_BOLD= C_RED= C_GREEN= C_YELLOW= C_BLUE=
fi

info()  { printf '%s==>%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
ok()    { printf '%s  ok%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()  { printf '%swarn%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
die()   { printf '%sfail%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }
step()  { printf '\n%s%s==> %s%s\n' "$C_BOLD" "$C_BLUE" "$*" "$C_RESET"; }

DRY_RUN=${DRY_RUN:-0}

# run: execute a command, or just print it in dry-run mode.
run() {
  if (( DRY_RUN )); then
    printf '%s[dry-run]%s' "$C_DIM" "$C_RESET"
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

require_cmd() {
  command -v -- "$1" >/dev/null 2>&1 || die "Required command not found: $1"
}

# sudo_run: run a command via sudo. install.sh keeps the sudo timestamp warm
# for the whole run, so this never prompts mid-step.
sudo_run() {
  run sudo -- "$@"
}

omarchy_installed() {
  command -v omarchy >/dev/null 2>&1 ||
    [[ -d ${OMARCHY_PATH:-/usr/share/omarchy} ]]
}

# backup_existing <absolute-path>
# Copies whatever currently lives at <path> into $SAFETY_DIR, preserving its
# path relative to $HOME, so a fresh install's defaults can be recovered.
backup_existing() {
  local target=$1
  [[ -e $target || -L $target ]] || return 0
  [[ -n ${SAFETY_DIR:-} ]] || die "SAFETY_DIR is not set"

  local rel=${target#"$HOME"/}
  local dest="$SAFETY_DIR/$rel"

  run mkdir -p "$(dirname "$dest")"
  run cp -a -- "$target" "$dest"
}

# install_file <source> <destination>
install_file() {
  local src=$1 dest=$2
  [[ -f $src ]] || die "Missing backup file: $src"

  # Re-runs are cheap and quiet: an identical file is left untouched.
  if [[ -f $dest ]] && cmp -s -- "$src" "$dest"; then
    return 0
  fi

  backup_existing "$dest"
  run mkdir -p "$(dirname "$dest")"
  run cp -p -- "$src" "$dest"
}

# Escape $HOME for the replacement side of a sed s|...|...| command.
_sed_home_replacement() {
  local home=${HOME//\\/\\\\}
  home=${home//&/\\&}
  home=${home//|/\\|}
  printf '%s' "$home"
}

# install_file_home <source> <destination>
# Like install_file, but replaces the @HOME@ placeholder with the real home.
# Use it for files that must contain an absolute home path (desktop entries,
# JSON config) so the backup is not tied to one username.
install_file_home() {
  local src=$1 dest=$2 tmp home
  [[ -f $src ]] || die "Missing backup file: $src"

  home=$(_sed_home_replacement)
  tmp=$(mktemp)
  sed "s|@HOME@|$home|g" -- "$src" >"$tmp"

  if [[ -f $dest ]] && cmp -s -- "$tmp" "$dest"; then
    rm -f -- "$tmp"
    return 0
  fi

  backup_existing "$dest"
  run mkdir -p "$(dirname "$dest")"
  if (( DRY_RUN )); then
    rm -f -- "$tmp"
    printf '%s[dry-run]%s render %q -> %q\n' "$C_DIM" "$C_RESET" "$src" "$dest"
    return 0
  fi
  run install -m 644 -- "$tmp" "$dest"
  rm -f -- "$tmp"
}

# render_home_file <installed-path>
# Replace @HOME@ in a file that install_tree has already copied.
render_home_file() {
  local path=$1 home
  [[ -f $path ]] || return 0
  home=$(_sed_home_replacement)
  run sed -i "s|@HOME@|$home|g" -- "$path"
}

# install_tree <source-dir> <destination-dir>
# Merges the source directory into the destination (adds/overwrites, never
# deletes) so it is safe to run over an existing Omarchy config. Backs up only
# the files that actually change, which matters for the wallpaper store.
install_tree() {
  local src=$1 dest=$2 entry name
  [[ -d $src ]] || die "Missing backup directory: $src"
  run mkdir -p "$dest"

  for entry in "$src"/* "$src"/.[!.]* "$src"/..?*; do
    [[ -e $entry || -L $entry ]] || continue
    name=${entry##*/}

    if [[ -L $entry ]]; then
      backup_existing "$dest/$name"
      run ln -sfn -- "$(readlink -- "$entry")" "$dest/$name"
    elif [[ -d $entry ]]; then
      install_tree "$entry" "$dest/$name"
    else
      install_file "$entry" "$dest/$name"
    fi
  done
}

# fetch_wallpapers
# Ensure $BACKUP_DIR/wallpapers/ contains the wallpaper files, before any step
# that depends on them runs.
#
# `wallpapers.zip` is NOT committed to git; it is published as a GitHub
# Release asset. On a private repo, downloading it needs `gh` auth (or a
# token via WALLPAPER_ZIP_URL + GITHUB_TOKEN).
#
# Source order:
#   1. $BACKUP_DIR/wallpapers/        already unzipped
#   2. $WALLPAPER_ZIP                 explicit path to a wallpaper zip
#   3. $BACKUP_DIR/wallpapers.zip     a zip sitting in the backup (not in git)
#   4. $WALLPAPER_ZIP_URL             downloaded with curl, then extracted
#   5. GitHub Release asset wallpapers.zip via `gh release download -p wallpapers.zip`
#
# The zip may contain a top-level wallpapers/ directory or bare image files;
# both are handled. Extraction goes to a temporary directory and only then
# populates $BACKUP_DIR/wallpapers/, so a half-failed extract can't leave a
# truncated wallpaper store. In dry-run nothing is changed.
#
# Optional env:
#   WALLPAPER_REPO         owner/repo for `gh -R` (default: infer from origin)
#   WALLPAPER_RELEASE_TAG  release tag (default: latest release)
#   GITHUB_TOKEN / GH_TOKEN  bearer token for curl WALLPAPER_ZIP_URL downloads
fetch_wallpapers() {
  local backup_dir=${BACKUP_DIR:?BACKUP_DIR is not set}
  local dest="$backup_dir/wallpapers"
  local zip="${WALLPAPER_ZIP:-}"
  local url="${WALLPAPER_ZIP_URL:-}"
  local repo_zip="$backup_dir/wallpapers.zip"
  local repo="${WALLPAPER_REPO:-}"
  local tag="${WALLPAPER_RELEASE_TAG:-}"
  local token="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
  local tmp downloaded="" src

  # 1. already unzipped?
  if [[ -d $dest ]] && [[ -n $(find "$dest" -mindepth 1 -print -quit 2>/dev/null) ]]; then
    return 0
  fi

  # dry-run: report source, change nothing.
  if (( DRY_RUN )); then
    if [[ -n $zip && -f $zip ]]; then
      printf '%s[dry-run]%s extract wallpaper zip %q -> %q\n' "$C_DIM" "$C_RESET" "$zip" "$dest"
    elif [[ -f $repo_zip ]]; then
      printf '%s[dry-run]%s extract wallpaper zip %q -> %q\n' "$C_DIM" "$C_RESET" "$repo_zip" "$dest"
    elif [[ -n $url ]]; then
      printf '%s[dry-run]%s curl -fL %q -o <tmp>\n' "$C_DIM" "$C_RESET" "$url"
      printf '%s[dry-run]%s extract downloaded wallpaper zip -> %q\n' "$C_DIM" "$C_RESET" "$dest"
    elif command -v gh >/dev/null 2>&1; then
      printf '%s[dry-run]%s gh release download -p wallpapers.zip%s%s -> <tmp>\n' "$C_DIM" "$C_RESET" \
        "${repo:+ -R $repo}" "${tag:+ $tag}"
      printf '%s[dry-run]%s extract downloaded wallpaper zip -> %q\n' "$C_DIM" "$C_RESET" "$dest"
    else
      die "No wallpapers: need $dest/, $repo_zip, WALLPAPER_ZIP, WALLPAPER_ZIP_URL, or a GitHub Release asset wallpapers.zip (gh)"
    fi
    return 0
  fi

  # resolve a zip source
  if [[ -n $zip ]]; then
    [[ -f $zip ]] || die "WALLPAPER_ZIP not found: $zip"
    zip=$zip
  elif [[ -f $repo_zip ]]; then
    zip=$repo_zip
  elif [[ -n $url ]]; then
    require_cmd curl
    downloaded=$(mktemp "${TMPDIR:-/tmp}/wallpapers.XXXXXX.zip")
    info "Downloading wallpapers: $url"
    local curl_args=(-fL --retry 3 --retry-delay 1 -o "$downloaded")
    [[ -n $token ]] && curl_args+=(-H "Authorization: Bearer $token")
    if ! curl "${curl_args[@]}" "$url"; then
      rm -f "$downloaded"
      die "Failed to download wallpaper zip: $url"
    fi
    [[ -s $downloaded ]] || { rm -f "$downloaded"; die "Downloaded wallpaper zip is empty"; }
    zip=$downloaded
  else
    # GitHub Release asset on a private repo: `gh` uses your existing gh auth.
    if command -v gh >/dev/null 2>&1; then
      downloaded=$(mktemp "${TMPDIR:-/tmp}/wallpapers.XXXXXX.zip")
      local args=(release download -p wallpapers.zip -O "$downloaded" --clobber)
      [[ -n $repo ]] && args+=(-R "$repo")
      [[ -n $tag ]] && args+=("$tag")
      info "Downloading wallpapers.zip release asset"
      if ! (cd "$backup_dir" && gh "${args[@]}"); then
        rm -f "$downloaded"
        die "Failed to download wallpapers.zip release asset (is gh authenticated? is it pushed? try WALLPAPER_RELEASE_TAG=... or WALLPAPER_REPO=...)"
      fi
      [[ -s $downloaded ]] || { rm -f "$downloaded"; die "Downloaded wallpaper zip is empty"; }
      zip=$downloaded
    else
      die "No wallpapers: need $dest/, $repo_zip, WALLPAPER_ZIP, WALLPAPER_ZIP_URL, or a GitHub Release asset wallpapers.zip (install gh)"
    fi
  fi

  require_cmd unzip
  if ! unzip -tq "$zip" >/dev/null 2>&1; then
    [[ -z $downloaded ]] || rm -f "$downloaded"
    die "Wallpaper zip is corrupt: $zip"
  fi

  tmp=$(mktemp -d "${TMPDIR:-/tmp}/wallpapers.XXXXXX")
  if ! unzip -q -o "$zip" -d "$tmp"; then
    rm -rf "$tmp"
    [[ -z $downloaded ]] || rm -f "$downloaded"
    die "Failed to extract wallpaper zip: $zip"
  fi

  # locate the source inside the zip: `wallpapers/` or bare files at top level.
  src=$tmp
  [[ -d $tmp/wallpapers ]] && src="$tmp/wallpapers"

  mkdir -p "$dest"
  if ! cp -a "$src"/. "$dest"/; then
    rm -rf "$tmp"
    [[ -z $downloaded ]] || rm -f "$downloaded"
    die "Failed to populate $dest"
  fi

  rm -rf "$tmp"
  [[ -z $downloaded ]] || rm -f "$downloaded"
  info "Wallpapers extracted to $dest"
}

# fetch_apps
# Ensure $BACKUP_DIR/apps/ exists, extracting apps.zip before any step that
# needs app payloads. apps.zip is NOT committed to git; it is published as a
# GitHub Release asset (alongside wallpapers.zip). On a private repo,
# downloading needs `gh` auth (or APPS_ZIP_URL + GITHUB_TOKEN).
#
# Source order:
#   1. $BACKUP_DIR/apps/                 already unzipped
#   2. $APPS_ZIP                         explicit path to an apps zip
#   3. $BACKUP_DIR/apps.zip              a zip sitting in the backup (not in git)
#   4. $APPS_ZIP_URL                     downloaded with curl, then extracted
#   5. GitHub Release asset apps.zip via `gh release download -p apps.zip`
#
# Optional env:
#   APPS_REPO         owner/repo for `gh -R` (default: infer from origin)
#   APPS_RELEASE_TAG  release tag (default: wallpapers, or latest if empty is used explicitly)
#   GITHUB_TOKEN / GH_TOKEN  bearer token for curl APPS_ZIP_URL downloads
fetch_apps() {
  local backup_dir=${BACKUP_DIR:?BACKUP_DIR is not set}
  local dest="$backup_dir/apps"
  local zip="${APPS_ZIP:-}"
  local url="${APPS_ZIP_URL:-}"
  local repo_zip="$backup_dir/apps.zip"
  local repo="${APPS_REPO:-}"
  local tag="${APPS_RELEASE_TAG-wallpapers}"
  local token="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
  local tmp downloaded="" src

  # 1. already unzipped?
  if [[ -d $dest ]] && [[ -n $(find "$dest" -mindepth 1 -print -quit 2>/dev/null) ]]; then
    return 0
  fi

  # dry-run: report source, change nothing.
  if (( DRY_RUN )); then
    if [[ -n $zip && -f $zip ]]; then
      printf '%s[dry-run]%s extract apps zip %q -> %q\n' "$C_DIM" "$C_RESET" "$zip" "$dest"
    elif [[ -f $repo_zip ]]; then
      printf '%s[dry-run]%s extract apps zip %q -> %q\n' "$C_DIM" "$C_RESET" "$repo_zip" "$dest"
    elif [[ -n $url ]]; then
      printf '%s[dry-run]%s curl -fL %q -o <tmp>\n' "$C_DIM" "$C_RESET" "$url"
      printf '%s[dry-run]%s extract downloaded apps zip -> %q\n' "$C_DIM" "$C_RESET" "$dest"
    elif command -v gh >/dev/null 2>&1; then
      printf '%s[dry-run]%s gh release download -p apps.zip%s%s -> <tmp>\n' "$C_DIM" "$C_RESET" \
        "${repo:+ -R $repo}" "${tag:+ $tag}"
      printf '%s[dry-run]%s extract downloaded apps zip -> %q\n' "$C_DIM" "$C_RESET" "$dest"
    else
      die "No apps: need $dest/, $repo_zip, APPS_ZIP, APPS_ZIP_URL, or a GitHub Release asset apps.zip (gh)"
    fi
    return 0
  fi

  # resolve a zip source
  if [[ -n $zip ]]; then
    [[ -f $zip ]] || die "APPS_ZIP not found: $zip"
    zip=$zip
  elif [[ -f $repo_zip ]]; then
    zip=$repo_zip
  elif [[ -n $url ]]; then
    require_cmd curl
    downloaded=$(mktemp "${TMPDIR:-/tmp}/apps.XXXXXX.zip")
    info "Downloading apps: $url"
    local curl_args=(-fL --retry 3 --retry-delay 1 -o "$downloaded")
    [[ -n $token ]] && curl_args+=(-H "Authorization: Bearer $token")
    if ! curl "${curl_args[@]}" "$url"; then
      rm -f "$downloaded"
      die "Failed to download apps zip: $url"
    fi
    [[ -s $downloaded ]] || { rm -f "$downloaded"; die "Downloaded apps zip is empty"; }
    zip=$downloaded
  else
    if command -v gh >/dev/null 2>&1; then
      downloaded=$(mktemp "${TMPDIR:-/tmp}/apps.XXXXXX.zip")
      local args=(release download -p apps.zip -O "$downloaded" --clobber)
      [[ -n $repo ]] && args+=(-R "$repo")
      [[ -n $tag ]] && args+=("$tag")
      info "Downloading apps.zip release asset"
      if ! (cd "$backup_dir" && gh "${args[@]}"); then
        rm -f "$downloaded"
        die "Failed to download apps.zip release asset (is gh authenticated? is it pushed? try APPS_RELEASE_TAG=... or APPS_REPO=...)"
      fi
      [[ -s $downloaded ]] || { rm -f "$downloaded"; die "Downloaded apps zip is empty"; }
      zip=$downloaded
    else
      die "No apps: need $dest/, $repo_zip, APPS_ZIP, APPS_ZIP_URL, or a GitHub Release asset apps.zip (install gh)"
    fi
  fi

  require_cmd unzip
  if ! unzip -tq "$zip" >/dev/null 2>&1; then
    [[ -z $downloaded ]] || rm -f "$downloaded"
    die "Apps zip is corrupt: $zip"
  fi

  tmp=$(mktemp -d "${TMPDIR:-/tmp}/apps.XXXXXX")
  if ! unzip -q -o "$zip" -d "$tmp"; then
    rm -rf "$tmp"
    [[ -z $downloaded ]] || rm -f "$downloaded"
    die "Failed to extract apps zip: $zip"
  fi

  # locate the source inside the zip: `apps/` or bare files at top level.
  src=$tmp
  [[ -d $tmp/apps ]] && src="$tmp/apps"

  mkdir -p "$dest"
  if ! cp -a "$src"/. "$dest"/; then
    rm -rf "$tmp"
    [[ -z $downloaded ]] || rm -f "$downloaded"
    die "Failed to populate $dest"
  fi

  rm -rf "$tmp"
  [[ -z $downloaded ]] || rm -f "$downloaded"
  info "Apps extracted to $dest"
}
