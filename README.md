# Omarchy restore backup

A complete Omarchy (Arch + Hyprland) desktop setup, restorable with one command.
It installs the packages, themes, window-manager config, shell modes, wallpapers
and a few standalone apps that make up this setup.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/Bouzidi-Youssef/Backup/main/bootstrap.sh | bash
```

Dry-run first — prints every action without changing anything or asking for sudo:

```bash
curl -fsSL https://raw.githubusercontent.com/Bouzidi-Youssef/Backup/main/bootstrap.sh | bash -s -- --dry-run
```

Requirements: Arch/Omarchy with `bash`, `curl`, `git` and `unzip`. The real run
asks for `sudo` once, then keeps it alive for the rest of the install.

## What it does

`bootstrap.sh` downloads the latest version of this repository to
`~/.local/share/omarchy-backup` and runs `install.sh`, which:

1. Downloads the packaged assets (wallpapers and standalone apps).
2. Takes a safety copy of anything it is about to replace.
3. Runs the seven setup steps below, in order.
4. Asks you to log out and back in when it is done.

### 1. Desktop defaults

- Turns the Omarchy dock off.
- Switches the file manager to Nautilus (removing Folio, which cannot coexist
  with it).
- Installs the Yaru icon theme for Nautilus and keeps its colour matched to
  the active theme (purple for Catppuccin, olive for Gruvbox, blue for Nord,
  and so on), including on every theme and mode switch.
- Makes Foot the terminal used by the file manager and terminal keybinds.
- Installs hyprpaper as the wallpaper renderer.

### 2. Hyprland configuration

- Restores the Hyprland config: keybinds, input, monitors, window rules, idle,
  lock screen, wallpaper and autostart.
- Restarts the idle and night-light services so the new config is live.

### 3. Theme and wallpapers

- Installs the Catppuccin theme and applies it.
- Copies the wallpaper collection to `~/Wallpapers` and points every shell at
  that single folder, so no duplicates are stored.
- Sets the default wallpaper.

### 4. Desktop modes

- Sets up the three switchable desktop modes: **omarchy**, **Caelestia** and
  **end4**.
- Installs their shell configs, plugins and helper scripts.
- Keeps the last used mode active, defaulting to omarchy.

### 5. Packages

- Installs everything the setup needs: Nautilus, Dolphin, Foot, hyprpaper,
  VS Code, Sublime Text, Wine and the rest.
- Installs AUR packages with `yay`.
- Installs pipx tools.
- Handles Caelestia's shell package in a way that does not conflict with
  Omarchy's own Quickshell build.

### 6. Applications

- Restores **Aseprite** with its desktop entry and icons.
- Restores the **Casio fx-991ES PLUS C** calculator emulator inside Wine.
- Adds wallpaper cycling helpers for rotating the background.

### 7. Editor settings

- Restores VS Code settings, keybindings and snippets.
- Installs the VS Code extensions from a list, so they are current versions
  rather than a frozen copy.
- Restores Sublime Text settings.

## Notes

- **Safety copies**: anything replaced is backed up first under
  `~/.local/state/omarchy-restore/<timestamp>`.
- **Dry-run**: add `--dry-run` to see the full plan without changing anything.
- **Partial runs**: `./install.sh --only theme,apps` runs just the named steps
  (`desktop`, `hypr`, `theme`, `modes`, `packages`, `apps`, `editors`).
- **Re-running** the command updates an existing install instead of starting
  from scratch.

## Caelestia shell updates

`caelestia-shell` is pinned on purpose, because the upstream package would
replace Omarchy's Quickshell build. Normal system upgrades skip it; update it
manually with:

```bash
caelestia-shell-update
```

## Wallpaper rendering

The desktop uses hyprpaper for the resting image while the shell draws the
slanted transition, giving the same wipe animation as stock Omarchy without
flashing at the start or end of the transition.
