#!/usr/bin/env bash
# Omarchy restore automator.
#
# Runs the numbered steps in ./steps against a freshly installed Omarchy.
# Every file it is about to overwrite is first copied to
# ~/.local/state/omarchy-restore/<timestamp>/ (mirroring your $HOME paths).
#
# A step that needs root declares it with a line reading:
#     # sudo: required
# install.sh then authenticates once before the run and keeps the sudo
# timestamp warm, so steps can call sudo without prompting again.
set -Eeuo pipefail

BACKUP_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
export BACKUP_DIR

# shellcheck source=lib/common.sh
source "$BACKUP_DIR/lib/common.sh"

DRY_RUN=0
ASSUME_YES=0
NO_SUDO=0
ONLY=""
SUDO_KEEPALIVE_PID=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Restore this Omarchy backup onto a fresh Omarchy install.

Options:
  --dry-run       Show what would run, change nothing
  --only <step>   Run a single step (see --list)
  --list          List available steps
  --no-sudo       Never ask for sudo (steps that need it may fail)
  -y, --yes       Skip the confirmation prompt
  -h, --help      Show this help
EOF
}

step_files() {
  find "$BACKUP_DIR/steps" -maxdepth 1 -type f -name '[0-9][0-9]-*.sh' | sort
}

step_id() {
  local name
  name=$(basename "$1" .sh)
  printf '%s' "${name#*-}"
}

# The step files selected by --only, in run order.
selected_step_files() {
  local file
  while IFS= read -r file; do
    if [[ -z $ONLY || $ONLY == "$(step_id "$file")" ]]; then
      printf '%s\n' "$file"
    fi
  done < <(step_files)
}

step_needs_sudo() {
  grep -qx '# sudo: required' "$1" 2>/dev/null
}

any_step_needs_sudo() {
  local file
  while IFS= read -r file; do
    if step_needs_sudo "$file"; then
      return 0
    fi
  done < <(selected_step_files)
  return 1
}

list_steps() {
  local file
  while IFS= read -r file; do
    printf '  %-12s %s\n' "$(step_id "$file")" "${file#"$BACKUP_DIR"/}"
  done < <(step_files)
}

parse_args() {
  while (($#)); do
    case $1 in
      --dry-run) DRY_RUN=1 ;;
      --only)
        [[ -n ${2:-} ]] || die "--only needs a step name"
        ONLY=$2
        shift
        ;;
      --list) list_steps; exit 0 ;;
      --no-sudo) NO_SUDO=1 ;;
      -y | --yes) ASSUME_YES=1 ;;
      -h | --help) usage; exit 0 ;;
      *) die "Unknown option: $1 (try --help)" ;;
    esac
    shift
  done
  export DRY_RUN
}

preflight() {
  (( EUID != 0 )) || die "Run this as your normal user, not as root."
  [[ -d $HOME/.config ]] || die "No ~/.config in $HOME. Is this really your home?"
  omarchy_installed || die "Omarchy not found. This script expects a fresh Omarchy install."
  [[ -d $BACKUP_DIR/config ]] || die "Backup payload missing: $BACKUP_DIR/config"
}

run_steps() {
  local file id ran=0
  while IFS= read -r file; do
    id=$(step_id "$file")
    ran=1
    step "$id"
    DRY_RUN=$DRY_RUN SAFETY_DIR=$SAFETY_DIR bash "$file"
  done < <(selected_step_files)

  (( ran )) || die "No matching step${ONLY:+ named '$ONLY'}."
}

# Keep one sudo authentication alive for the whole run. The background loop
# refreshes the timestamp every 50s (default timeout is 15 minutes), so a long
# package step never stops to ask again.
stop_sudo_keepalive() {
  if [[ -n ${SUDO_KEEPALIVE_PID:-} ]]; then
    kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
    wait "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
    SUDO_KEEPALIVE_PID=""
  fi
}

start_sudo_session() {
  command -v sudo >/dev/null 2>&1 || die "A step needs sudo, but sudo is not installed."
  info "Asking for your password once; sudo stays unlocked for this run."
  sudo -v || die "sudo authentication failed."

  (
    while kill -0 "$$" 2>/dev/null; do
      sudo -n true 2>/dev/null || true
      sleep 50
    done
  ) &
  SUDO_KEEPALIVE_PID=$!

  trap stop_sudo_keepalive EXIT
  trap 'stop_sudo_keepalive; exit 130' INT TERM
}

main() {
  parse_args "$@"
  preflight

  STAMP=$(date +%Y%m%d-%H%M%S)
  SAFETY_DIR="$HOME/.local/state/omarchy-restore/$STAMP"
  export STAMP SAFETY_DIR

  if (( ! DRY_RUN && ! ASSUME_YES )); then
    printf 'Restore backup into %s? [y/N] ' "$HOME"
    read -r reply
    [[ $reply == [yY]* ]] || { info "Aborted."; exit 0; }
  fi

  if (( DRY_RUN )); then
    warn "Dry run: nothing will be changed."
  else
    mkdir -p "$SAFETY_DIR"
    info "Safety copies go to $SAFETY_DIR"

    if any_step_needs_sudo; then
      if (( NO_SUDO )); then
        warn "--no-sudo given: steps that need root may fail."
      else
        start_sudo_session
      fi
    fi
  fi

  # Apps are needed by step 5/50; wallpapers by step 20. Get the assets first,
  # before any step that depends on them runs.
  fetch_apps

  # Wallpapers are needed by step 20 (and anything that follows); get the
  # wallpaper zip first, before any step that depends on it runs.
  fetch_wallpapers

  run_steps

  if (( DRY_RUN )); then
    ok "Dry run complete."
  else
    ok "Done. Log out and back in if anything still looks off."
  fi
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  main "$@"
fi
