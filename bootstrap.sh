#!/usr/bin/env bash
# Remote bootstrap for the Omarchy backup.
#
# Public repo (one line):
#   curl -fsSL https://raw.githubusercontent.com/Bouzidi-Youssef/Backup/main/bootstrap.sh | bash
#
# Private repo:
#   curl -fsSL -H "Authorization: Bearer $(gh auth token)" \
#     https://raw.githubusercontent.com/Bouzidi-Youssef/Backup/main/bootstrap.sh | GITHUB_TOKEN=$(gh auth token) bash
#
# Works without gh for public repos. For private repos, gh auth or GITHUB_TOKEN is needed.
set -Eeuo pipefail

REPO_SLUG=${REPO_SLUG:-Bouzidi-Youssef/Backup}
REPO_URL=${REPO_URL:-https://github.com/${REPO_SLUG}.git}
REF=${BACKUP_REF:-main}
DEST=${BACKUP_DEST:-${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-backup}

export WALLPAPER_RELEASE_TAG=${WALLPAPER_RELEASE_TAG:-wallpapers}
export WALLPAPER_REPO=${WALLPAPER_REPO:-$REPO_SLUG}
export APPS_RELEASE_TAG=${APPS_RELEASE_TAG:-wallpapers}
export APPS_REPO=${APPS_REPO:-$REPO_SLUG}

# token: explicit env, else reuse `gh` auth for cloning + release assets.
if [[ -z ${GITHUB_TOKEN:-} && -z ${GH_TOKEN:-} ]] && command -v gh >/dev/null 2>&1; then
  if GITHUB_TOKEN=$(gh auth token 2>/dev/null); then
    export GITHUB_TOKEN
  fi
fi

command -v git >/dev/null 2>&1 || { echo "git is required" >&2; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "curl is required" >&2; exit 1; }

if command -v gh >/dev/null 2>&1; then
  gh auth setup-git >/dev/null 2>&1 || true
fi

mkdir -p "$(dirname "$DEST")"
if [[ -d $DEST/.git ]]; then
  git -C "$DEST" remote set-url origin "$REPO_URL" 2>/dev/null || true
  git -C "$DEST" fetch --depth 1 origin "$REF"
  git -C "$DEST" reset --hard FETCH_HEAD
else
  clone_url=$REPO_URL
  token="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
  if [[ -n $token && $REPO_URL == https://github.com/* ]]; then
    clone_url="https://x-access-token:${token}@github.com/${REPO_SLUG}.git"
  fi
  git clone --depth 1 --branch "$REF" "$clone_url" "$DEST"
fi

exec "$DEST/install.sh" -y "$@"
