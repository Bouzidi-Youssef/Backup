# Omarchy restore backup

`install.sh` replays this directory onto a fresh Omarchy install. The comments
in `install.sh` and `steps/*.sh` describe the full behavior; this file records
the one non-obvious package decision.

## Quickshell and Caelestia

Omarchy ships `quickshell` (a git build). Caelestia's AUR package,
`caelestia-shell`, declares a dependency on `quickshell-git`, which conflicts
with `quickshell`. Installing it as-is replaces Omarchy's package and makes
later `omarchy update` / `yay -Sua` runs stop on the conflict.

This backup avoids that:

- `packages/repo.txt` keeps Omarchy's `quickshell`.
- `steps/40-packages.sh` builds `caelestia-shell` from the AUR PKGBUILD with
  that one dependency rewritten from `quickshell-git` to `quickshell`.
- `caelestia-shell` is added to `IgnorePkg` in `/etc/pacman.conf`, so normal
  upgrades leave it alone instead of pulling `quickshell-git` back in.

### Updating Caelestia shell

`omarchy update` and `yay -Sua` will deliberately skip `caelestia-shell`. To
update it, run:

    caelestia-shell-update

That fetches the current AUR PKGBUILD, rewrites the dependency, and rebuilds
the package. If the PKGBUILD changes shape, the script stops instead of
installing a conflicting package. `caelestia-cli` is not affected and updates
normally through yay.

The shell itself runs on Omarchy's `quickshell` (the `omarchy/quickshell`
package, a git snapshot). Do not switch to `extra/quickshell`: Caelestia
explicitly requires a git build, not the tagged release.

## Desktop defaults

`steps/05-desktop.sh` runs before the Hyprland and theme steps because later
steps depend on what it installs:

- The dock is turned off first (`omarchy dock visibility off`), so it is
  already hidden for the rest of the install and the next login.
- Folio is removed (it and Nautilus both own
  `org.freedesktop.FileManager1.service`), then Nautilus, Yaru purple icons,
  `nautilus-open-any-terminal`, Foot, and hyprpaper are installed.
- The `omarchy-launch-files{,-cwd}` wrappers go to `/usr/local/bin`, and the
  Yaru theme hook is installed before `20-theme` runs `omarchy-theme-set`.
- The terminal keybinds use `omarchy-launch-terminal`, which resolves the
  default terminal from `xdg-terminals.list` (Foot on Omarchy) instead of
  hardcoding alacritty.

### end4

- `dolphin` is installed for end4: its dock and launcher pin
  `org.kde.dolphin`, and end4 expects it as its file manager. Nautilus stays
  the system default for `inode/directory` (SUPER+SHIFT+F and
  `omarchy-launch-files`); `40-packages` re-asserts that after installing
  Dolphin.
- end4's wallpaper picker is on SUPER+CTRL+SPACE. The end4 mode unbinds
  Omarchy's SUPER+CTRL+SPACE (background menu) and SUPER+SHIFT+T (btop) so the
  end4 selector is the only thing on that chord.
- The plain "Look in: … File name:" window is end4's *system file picker*
  (`kdialog`), not Dolphin. It appears when end4's "Use system file picker"
  setting is on or when the selector's "open_in_new" button is used; the
  default is the Quickshell wallpaper grid.

## One-line install

Public repo:

```bash
curl -fsSL https://raw.githubusercontent.com/Bouzidi-Youssef/Backup/main/bootstrap.sh | bash
```

Dry-run:

```bash
curl -fsSL https://raw.githubusercontent.com/Bouzidi-Youssef/Backup/main/bootstrap.sh | bash -s -- --dry-run
```

Private repo: prefix with `GITHUB_TOKEN=$(gh auth token)` (and add the auth header to curl), or run `gh auth login` first.

## Wallpaper zip

`steps/20-theme.sh` needs the wallpaper files. `install.sh` calls
`fetch_wallpapers` before any step that depends on wallpapers. It uses, in
order:

1. `$BACKUP_DIR/wallpapers/` if it already has files;
2. `$WALLPAPER_ZIP` (a local wallpaper zip);
3. `$BACKUP_DIR/wallpapers.zip` (a zip sitting in the backup, not in git);
4. `$WALLPAPER_ZIP_URL` (downloaded with `curl`);
5. the public GitHub Release asset URL (plain `curl`, no auth for public repos);
   falls back to `gh release download` if curl fails and `gh` is available.

The zip may contain a top-level `wallpapers/` directory or bare images. It's
extracted to a temporary directory first, then populated into
`$BACKUP_DIR/wallpapers/`. A dry-run changes nothing.

**`wallpapers.zip` is NOT committed to git**; it's published as a GitHub
Release asset. The extracted `wallpapers/` is not committed either.
Defaults: `WALLPAPER_REPO=Bouzidi-Youssef/Backup`, `WALLPAPER_RELEASE_TAG=wallpapers`.
For private repos set `GITHUB_TOKEN`/`GH_TOKEN` or use `gh auth login`.

## Wallpaper rendering

`config/omarchy/plugins/ghost.background` is a clone of Omarchy's background
service with hyprpaper support:

- hyprpaper draws the resting still wallpaper.
- The shell still draws the transition on the `Bottom` layer (above hyprpaper,
  below windows), so the slanted wipe is identical to stock Omarchy.
- hyprpaper is handed the new still only after the wipe's outgoing frame is
  painted, which avoids both a start flash and an end flash.

The Omarchy defaults re-enable hyprbars on every config load, so all three
modes (omarchy, Caelestia, end4) disable it in their own `hypr.lua`, which
loads last. `bar_color` is pinned to `rgb(1,1,1)` as a fallback in case it is
ever re-enabled. `20-theme` also pins the skeleton wallpaper from `wallpapers/`
after applying the theme.

The Yaru purple icon theme is kept in every mode and for both light and dark
themes: `20-yaru-purple` re-applies `Yaru-purple-dark` (dark) or `Yaru-purple`
(light) after `omarchy-theme-set`, and the Caelestia/end4 post-activate scripts
do the same so Nautilus keeps the icons after a mode switch.

## Apps payload

`apps/` is not committed to git. `apps.zip` is pushed as a GitHub Release
asset (alongside `wallpapers.zip`). `install.sh` calls `fetch_apps` before
app steps; it extracts `apps.zip` to `apps/`. Source order:
`apps/`, `$APPS_ZIP`, `apps.zip`, `$APPS_ZIP_URL`, then the public release
URL (plain `curl`, no auth for public repos), then `gh release download` as
fallback. Defaults: `APPS_REPO=Bouzidi-Youssef/Backup`,
`APPS_RELEASE_TAG=wallpapers`. The zip contains only Aseprite + Casio plus
the small Nautilus and wallpaper-cycling payloads; no Antigravity.

## VS Code extensions

The 1.4 GB `editors/vscode/extensions/` tree is not shipped. Use
`editors/vscode/extensions.txt` and `code --install-extension`. Step 60 runs
`code --install-extension` for each non-comment line. `local.omarchy-theme`
is left to Omarchy and not in the marketplace list.
