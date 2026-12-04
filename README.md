# Omarchy restore backup

Personal Omarchy (Arch/Hyprland) desktop restore. One command downloads this
repo, pulls the large assets, and applies the config/apps/theme on a fresh
Omarchy install.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/Bouzidi-Youssef/Backup/main/bootstrap.sh | bash
```

Dry-run first (no changes, no sudo, nothing downloaded except the bootstrap
itself):

```bash
curl -fsSL https://raw.githubusercontent.com/Bouzidi-Youssef/Backup/main/bootstrap.sh | bash -s -- --dry-run
```

Requirements: Arch/Omarchy, `bash`, `curl`, `git`, `unzip`. The real install
asks for `sudo` once (for packages and a few `/usr/local/bin` helpers). Private
repo: run `gh auth login` or set `GITHUB_TOKEN` before the command.

## What it does (in order)

`bootstrap.sh` clones/updates this repo to
`~/.local/share/omarchy-backup` (`BACKUP_DEST` overrides it) and runs
`install.sh -y`.

`install.sh` then:

1. **Fetches large assets before any step uses them.**
   - `apps.zip` (Aseprite + Casio emulator + small Nautilus/wallpaper helper
     payloads) is downloaded from the GitHub Release asset and extracted to
     `apps/`.
   - `wallpapers.zip` is downloaded from the GitHub Release asset and extracted
     to `wallpapers/`.
   - Source order for each: existing local dir, explicit `$APPS_ZIP` /
     `$WALLPAPER_ZIP`, local zip file, explicit `$APPS_ZIP_URL` /
     `$WALLPAPER_ZIP_URL`, then the public release URL
     (`Bouzidi-Youssef/Backup`, tag `wallpapers`) via plain `curl`; `gh
     release download` is used as a fallback. Existing extracted dirs are
     reused.

2. **Asks for sudo once** (kept alive for the run) and creates a safety backup
   dir at `~/.local/state/omarchy-restore/<timestamp>`.

3. **Runs the restore steps in this order:**

   1. `steps/05-desktop.sh` — desktop defaults
      - Turns the Omarchy dock off (`omarchy-dock visibility off`).
      - Removes Folio (conflicts with Nautilus over
        `org.freedesktop.FileManager1.service`).
      - Installs `nautilus`, `yaru-icon-theme`, `nautilus-open-any-terminal`,
        `foot`, `hyprpaper`.
      - Installs `omarchy-launch-files` / `omarchy-launch-files-cwd` wrappers to
        `/usr/local/bin` and makes Nautilus the default file manager
        (`inode/directory`).
      - Installs the Yaru-purple theme hook and sets Yaru purple icons.
      - Configures `nautilus-open-any-terminal` to use Foot.

   2. `steps/10-hypr.sh` — Hyprland config
      - Installs Hyprland config files (`autostart`, `bindings`, `input`,
        `looknfeel`, `monitors`, `hypridle/lock/paper/sunset`, rules, env,
        scripts, etc.) into `~/.config/hypr/`.
      - Leaves `mode.lua`/mode symlinks to the mode step.
      - Restarts `hypridle`/`hyprsunset` when the Omarchy session is running.

   3. `steps/20-theme.sh` — theme + wallpapers
      - Copies wallpapers into `~/Wallpapers` and links Omarchy/Caelestia/end4
        background locations to that store (no duplicates).
      - Installs the `catppuccin-dark` theme into
        `~/.config/omarchy/themes/catppuccin-dark`.
      - Applies it with `omarchy-theme-set catppuccin-dark`.
      - Sets the skeleton wallpaper as the current background.

   4. `steps/30-modes.sh` — Omarchy/Caelestia/end4 modes
      - Installs Omarchy mode configs and the `ghost.background` plugin.
      - Installs Caelestia config and end4 (illogical-impulse quickshell +
        Hyprland scripts/config).
      - Renders `@HOME@` placeholders in end4 config files for the current user.
      - Installs mode helper scripts to `~/.local/bin` (`omarchy-mode-*`,
        `caelestia*`, wallpaper helpers).
      - Points Hyprland at the active mode (`omarchy` by default, or the saved
        mode) via `mode.conf`/`mode.lua` symlinks.
      - If the shell is running, rescans plugins, disables
        `omarchy.background`, enables `ghost.background`, and restarts the
        shell.

   5. `steps/40-packages.sh` — packages
      - Installs repo packages from `packages/repo.txt` with `pacman` (includes
        `nautilus`, `foot`, `hyprpaper`, `dolphin`, `sublime-text-4`, `code`,
        Wine deps, etc.).
      - Re-asserts Nautilus as the default `inode/directory` handler after
        Dolphin is installed.
      - Builds `caelestia-shell` from the AUR PKGBUILD but rewrites its
        `quickshell-git` dependency to `quickshell` (see note below), then adds
        `caelestia-shell` to `IgnorePkg`.
      - Installs AUR packages from `packages/aur.txt` with `yay`, skipping
        `caelestia-shell`.
      - Installs pipx packages from `packages/pipx.txt`.

   6. `steps/50-apps.sh` — app payloads
      - Restores **Aseprite** to `~/.local/share/aseprite`, links
        `~/.local/bin/aseprite`, installs its desktop entry/icons.
      - Restores **Casio fx-991ES PLUS C Emulator** into `~/.wine` (prefix
        created with `wineboot` if missing), installs its MFC DLLs, imports the
        bundled registry files, installs desktop entry/icons.
      - Installs wallpaper-cycling helpers (`omarchy-theme-bg-next/prev`) to
        `/usr/local/bin`.
      - Refreshes desktop/icon caches. (No Antigravity payload.)

   7. `steps/60-editors.sh` — editor settings
      - Restores Sublime Text `Packages/User` settings.
      - Restores VS Code `settings.json`, `keybindings.json`, and snippets.
      - Installs VS Code extensions listed in `editors/vscode/extensions.txt`
        with `code --install-extension` (the 1.4 GB extensions dir is not
        shipped).

4. **Finishes.** Log out and back in if anything still looks off.

## What's in this repo / what is not

In git:
- `install.sh`, `bootstrap.sh`, `lib/`, `steps/`
- Hyprland/Omarchy/Caelestia/end4 configs, theme, mode scripts
- Small app helpers (`apps/nautilus`, `apps/omarchy-theme-bg`) *only when
  present locally*; the full app payload is shipped as a release asset
- VS Code settings/keybindings/snippets + `editors/vscode/extensions.txt`
- Sublime settings

Not in git (downloaded as release assets or kept local):
- `apps.zip` — GitHub Release asset (`wallpapers` release). Contains Aseprite +
  Casio + small app helpers. No Antigravity.
- `wallpapers.zip` — GitHub Release asset (`wallpapers` release).
- `editors/vscode/extensions/` — intentionally not shipped; extensions are
  installed from `extensions.txt`.
- `Items/`, `Items.zip` — personal data/credentials, never committed.

## Notes

- **Safety copies:** existing files replaced by the installer are copied under
  `~/.local/state/omarchy-restore/<timestamp>`.
- **Dry-run:** `./install.sh --dry-run -y` (or pass `--dry-run` through the
  bootstrap command) prints actions without changing anything.
- **Selective run:** `./install.sh --only desktop,hypr,theme` (steps:
  `desktop`, `hypr`, `theme`, `modes`, `packages`, `apps`, `editors`).
- **Public/private:** the command above works with no token when the repo and
  release assets are public. For a private repo use `gh auth login` or
  `GITHUB_TOKEN`.

## Quickshell and Caelestia

Omarchy ships `quickshell` (a git build). Caelestia's AUR package,
`caelestia-shell`, declares a dependency on `quickshell-git`, which conflicts
with `quickshell`. This backup avoids that:

- `packages/repo.txt` keeps Omarchy's `quickshell`.
- `steps/40-packages.sh` builds `caelestia-shell` from the AUR PKGBUILD with
  that one dependency rewritten from `quickshell-git` to `quickshell`.
- `caelestia-shell` is added to `IgnorePkg` in `/etc/pacman.conf`.

Update Caelestia shell manually (not via `yay -Sua`):

```bash
caelestia-shell-update
```

## Wallpaper rendering

`config/omarchy/plugins/ghost.background` is a clone of Omarchy's background
service with hyprpaper support:

- hyprpaper draws the resting still wallpaper.
- The shell still draws the transition on the `Bottom` layer (above hyprpaper,
  below windows), so the slanted wipe is identical to stock Omarchy.
- hyprpaper is handed the new still only after the wipe's outgoing frame is
  painted, which avoids both a start flash and an end flash.

All three modes (omarchy, Caelestia, end4) disable hyprbars in their own
`hypr.lua`. `bar_color` is pinned to `rgb(1,1,1)` as a fallback.
