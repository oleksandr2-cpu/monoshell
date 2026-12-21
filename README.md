# monoshell

A minimal monochrome Quickshell shell for Hyprland (Wayland).

Includes:
- **Top bar** (`shell.qml`) — workspaces, active window title, clock, volume (PipeWire), battery (auto-hidden on desktops), system tray, wallpaper button, settings button, and a power menu.
- **App launcher** (`Launcher.qml`) — rofi-style centered overlay with fuzzy/subsequence filtering, keyboard navigation, and IPC toggle (`qs ipc call launcher toggle`).
- **Wallpaper switcher** (`WallpaperSwitcher.qml`) — monochrome overlay that lists images from `~/Pictures/Wallpapers`, applies the selected wallpaper with `swaybg`, and persists it in `~/.config/hypr/hyprland.lua`.
- **Lock screen** (`LockSurface.qml` + `LockContext.qml`) — Noctalia-inspired lock screen with PAM authentication, clock/date, wallpaper backdrop, and themed styling. Toggle with `qs ipc call lock lock` (or `SUPER + L`).
- **Setup wizard** — first-run wizard to pick language, theme, bar position, wallpaper colors, and wallpapers folder (can be re-opened from Settings).
- **Bar position** — place the bar on top, bottom, left, or right (configurable in Settings / Setup wizard).
- **Windows overview** — Niri-inspired overview overlay showing open windows; click to focus (toggle via bar button or `qs ipc call overview toggle`).
- **Layout switch** — toggle between Hyprland `scrolling` and `dwindle` from Settings; updates `~/.config/hypr/hyprland.lua` and reloads.
- **Dock** — ported Ryoku dock on the edge opposite the bar, fully themed from the active monoshell colourscheme (Matte Black, Gruvbox Dark, Catppuccin Mocha, Rose Pine, and wallpaper-derived palettes): cursor-tracked magnification, shared hover name label, per-window running indicators (3 dots, bar for 4+), active inversion, launch bounce, left-click focus/launch (cycles windows), middle-click new instance, right-click context menu (Open/New window, Pin/Unpin, Close), and drag-to-reorder pinned items. Pinned apps stay first with running-unpinned apps after a separator. Always auto-hides and reveals on pointer proximity at its screen edge; offers Ryoku dock styles (Islands, Rail, Ledger, Tanzaku, Seal) in Settings.
- **Keybinds menu** — bar button opens a menu listing Hyprland binds from `~/.config/hypr/hyprland.lua`; select a bind, press Enter, press a new combo to update it (auto-applies + reloads Hyprland).
- **Settings** — built-in settings overlay (font, clock on/off, language, theme, wallpaper colors, bar position, layout, dock style, setup wizard), saved to `~/.config/quickshell/monoshell.json`.

## Preview

Monochrome palette (near-black background, white/gray text), `Iosevka Nerd Font` / `JetBrainsMono Nerd Font`, thin borders. The launcher shows a small ASCII skyline (`launcher_art.txt`) on the left panel.

## Dependencies

- [Quickshell](https://quickshell.org/) (tested on 0.3.x)
- Hyprland (workspace/window integration uses `Quickshell.Hyprland` + Hyprland IPC)
- PipeWire + WirePlumber (`wpctl`) for volume control
- A Nerd Font (e.g. `ttf-jetbrains-mono-nerd` / `ttf-iosevka-nerd`)
- `kitty` (used to launch terminal apps from the launcher)

Arch Linux:

```sh
sudo pacman -S --needed quickshell pipewire wireplumber kitty ttf-jetbrains-mono-nerd
```

## Install

Clone the repo and run the installer:

```sh
git clone https://github.com/oleksandr2-cpu/monoshell.git
cd monoshell
./install.sh
```

The installer copies the shell QML files, `launcher_art.txt`, and `pam/password.conf` into `~/.config/quickshell/` (existing files are backed up to `~/.config/quickshell/backup-<timestamp>/`).

It also adds Hyprland keybinds (if missing) to `hyprland.lua` / `hyprland.conf`:
- `SUPER + D` — launcher
- `SUPER + W` — wallpaper switcher
- `SUPER + L` — lock screen

Then run the shell:

```sh
qs -n
```

### Manual install

```sh
mkdir -p ~/.config/quickshell/pam
cp shell.qml Launcher.qml WallpaperSwitcher.qml LockContext.qml LockSurface.qml launcher_art.txt ~/.config/quickshell/
cp pam/password.conf ~/.config/quickshell/pam/
qs -n
```

### Update

```sh
cd monoshell
git pull
./install.sh
```

## Hyprland setup

The installer automatically adds (if missing):
- autostart: `qs -n`
- `SUPER + D` — launcher toggle
- `SUPER + W` — wallpaper switcher toggle
- `SUPER + L` — lock screen

Reload Hyprland after install if needed:

```sh
hyprctl reload
```

## Files

- `shell.qml` — shell root + bar
- `Launcher.qml` — launcher overlay window (imported by `shell.qml`)
- `WallpaperSwitcher.qml` — wallpaper picker overlay (imported by `shell.qml`)
- `LockContext.qml` — PAM authentication context for the lock screen
- `LockSurface.qml` — lock screen UI (clock, password input, wallpaper backdrop)
- `pam/password.conf` — PAM service config used by the lock screen
- `launcher_art.txt` — ASCII art shown in the launcher
- `fonts/` — bundled fonts (Departure Mono, Hasklug Nerd Font Mono, Maple Mono NF; SIL OFL 1.1), installed to `~/.local/share/fonts/` by `install.sh`
- `install.sh` — installer script (copies shell files into `~/.config/quickshell/`)

## Settings

Open settings from the gear button in the bar. Available options:

- **Font** — cycle between JetBrainsMono Nerd Font, Iosevka Nerd Font, Departure Mono (bundled), Hasklug Nerd Font Mono (bundled), Maple Mono NF (bundled), FiraCode Nerd Font, Hack Nerd Font, monospace
- **Clock** — show/hide clock in the bar
- **Language** — English, Ukrainian (`uk`), Polish (`pl`)
- **Theme** — Matte Black, Gruvbox Dark, Catppuccin Mocha, Rose Pine (applies to bar, launcher, settings, power menu, wallpaper switcher).
- **Wallpaper colors** — (off by default) when enabled, extracts colors from the current wallpaper (ImageMagick) and applies them to bar, launcher, wallpaper switcher, settings, and power menu.

> **WARNING:** Don't use the Wallpaper colors feature with dark wallpapers applied — it may look awful. Use it only on bright/colored wallpapers.

Settings are saved to:

```text
~/.config/quickshell/monoshell.json
```

## Notes

- Power menu is a built-in Quickshell overlay (no zenity/GNOME dependency).
- The launcher reads desktop entries via `DesktopEntries` and launches terminal apps in `kitty`.
- Wallpaper switcher expects wallpapers in `~/Pictures/Wallpapers` (`jpg/jpeg/png/webp`) and uses `swaybg`.
- Quickshell hot-reloads QML on change; to restart manually: `pkill -x qs; qs -n &`
