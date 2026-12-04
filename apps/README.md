# Standalone app payload

These are the applications that are not installed by pacman/yay. They are
restored by `steps/50-apps.sh`.

## Aseprite

- Source: `~/.local/share/aseprite`
- Restored to: `~/.local/share/aseprite`
- Also restores: `~/.local/bin/aseprite` symlink, `aseprite.desktop`, and the
  hicolor icons.
- Size: about 150 MB.

## Casio fx-991ES PLUS C Emulator

- Source: `~/.wine/drive_c/Program Files (x86)/CASIO`
- Restored to: the same path inside `~/.wine`.
- Wine: `wine` and `winetricks` are installed by the package step. If `~/.wine`
  does not exist, the app step runs `wineboot -u` first.
- The emulator is a 32-bit MFC application. Wine ships `msvcp100`/`msvcr100`
  but not MFC, so the payload includes:
  - `wine/syswow64/mfc100.dll`
  - `wine/syswow64/mfc100u.dll`
- CASIO settings are preserved through the exported registry files in
  `registry/` (`HKCU\Software\CASIO` and
  `HKLM\Software\Wow6432Node\CASIO`).
- Also restores: `fx-991ES PLUS C Emulator.desktop` and its hicolor icons.
- Size: about 16 MB.

This intentionally does not back up the whole `~/.wine` prefix. Other Wine
apps and their settings are not part of this payload.

The Aseprite desktop entry uses `Exec=aseprite` and `Icon=aseprite`, and its
`~/.local/bin` symlink is relative, so nothing depends on the old username.
The Casio desktop entry keeps a `@HOME@` placeholder that
`install_file_home` renders to the current user's home. App preferences
outside the Casio registry (Aseprite config) are not included, so Aseprite
starts with fresh settings.
