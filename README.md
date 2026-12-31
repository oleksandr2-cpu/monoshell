# monoshell

A minimal monochrome Quickshell shell for Hyprland and niri (Wayland).

Includes:
- **Top bar** (`shell.qml`) — workspaces, active window title, clock, a New Year countdown shown on December 31, volume (PipeWire), battery (auto-hidden on desktops), system tray, wallpaper button, settings button, and a power menu.
- **App launcher** (`Launcher.qml`) — rofi-style centered overlay with fuzzy/subsequence filtering, keyboard navigation, and IPC toggle (`qs ipc call launcher toggle`). At midnight on New Year it opens a full-screen celebration with only falling snowflakes and a **Happy New Year!** greeting (auto-closes after 15 seconds; click or press any key to dismiss).
- **Wallpaper switcher** (`WallpaperSwitcher.qml`) — monochrome overlay that lists images from `~/Pictures/Wallpapers`, applies the selected wallpaper with `swaybg`, and persists it in `~/.config/hypr/hyprland.lua` (Hyprland) or `~/.config/niri/config.kdl` (niri).
- **Lock screen** (`LockSurface.qml` + `LockContext.qml`) — Noctalia-inspired lock screen with PAM authentication, clock/date, wallpaper backdrop, and themed styling. Toggle with `qs ipc call lock lock` (or `SUPER + L`).
- **Setup wizard** — first-run wizard to pick language, theme, bar position, wallpaper colors, and wallpapers folder (can be re-opened from Settings).
- **Bar position** — place the bar on top, bottom, left, or right (configurable in Settings / Setup wizard).
- **Windows overview** — Niri-inspired overview overlay showing open windows; click to focus (toggle via bar button or `qs ipc call overview toggle`).
- **Layout switch** — (Hyprland only) toggle between `scrolling` and `dwindle` from Settings; updates `~/.config/hypr/hyprland.lua` and reloads.
- **Dock** — ported Ryoku dock on the edge opposite the bar, fully themed from the active monoshell colourscheme (Matte Black, Gruvbox Dark, Catppuccin Mocha, Rose Pine, seasonal New Year red-green gradient with snowfall, and wallpaper-derived palettes): cursor-tracked magnification, shared hover name label, per-window running indicators (3 dots, bar for 4+), active inversion, launch bounce, left-click focus/launch (cycles windows), middle-click new instance, right-click context menu (Open/New window, Pin/Unpin, Close), and drag-to-reorder pinned items. Pinned apps stay first with running-unpinned apps after a separator. Always auto-hides and reveals on pointer proximity at its screen edge; offers Ryoku dock styles (Islands, Rail, Ledger, Tanzaku, Seal) in Settings.
- **Keybinds menu** — bar button opens a menu listing Hyprland binds from `~/.config/hypr/hyprland.lua` or niri binds from `~/.config/niri/config.kdl`; select a bind, press Enter, press a new combo to update it (auto-applies + reloads the active compositor).
- **Settings** — built-in settings overlay (font, clock on/off, language, theme, wallpaper colors, bar position, layout, dock style, setup wizard), saved to `~/.config/quickshell/monoshell.json`. Under niri the layout row is hidden.
- **Hyprland and niri** — workspaces, active window title, dock, overview, wallpaper, lock screen and keybinds are driven by native IPC (`wm_helper.py`, `wallpaper_helper.py`, `keybinds_helper.py`); the compositor is detected from `NIRI_SOCKET` / `HYPRLAND_INSTANCE_SIGNATURE`.

## Preview

Monochrome palette (near-black background, white/gray text), `Iosevka Nerd Font` / `JetBrainsMono Nerd Font`, thin borders. The launcher shows a small ASCII skyline (`launcher_art.txt`) on the left panel.

## Dependencies

- [Quickshell](https://quickshell.org/) (tested on 0.3.x)
- Hyprland or niri (workspace/window integration uses native Hyprland/niri IPC via helper scripts)
- Python 3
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

The installer copies the shell QML files, helper scripts, `launcher_art.txt`, and `pam/password.conf` into `~/.config/quickshell/` (existing files are backed up to `~/.config/quickshell/backup-<timestamp>/`).

It also adds Hyprland keybinds (if missing) to `hyprland.lua` / `hyprland.conf`, and niri autostart/keybinds to `niri/config.kdl` when present:
- `SUPER + D` / `Mod+D` — launcher
- `SUPER + W` / `Mod+W` — wallpaper switcher
- `SUPER + L` / `Mod+L` — lock screen
- `SUPER + Tab` / `Mod+Tab` — overview

For niri, existing keybindings are never overwritten; conflicts are reported so you can update them manually.

Then run the shell:

```sh
qs -n
```

### Manual install

```sh
mkdir -p ~/.config/quickshell/pam
cp shell.qml GradientSurface.qml Snowfall.qml Launcher.qml WallpaperSwitcher.qml LockContext.qml LockSurface.qml Dock*.qml launcher_art.txt keybinds_helper.py wm_helper.py wallpaper_helper.py ~/.config/quickshell/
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

## niri setup

monoshell detects niri when `NIRI_SOCKET` is set and talks to it directly (`niri msg` / JSON IPC), so it no longer requires `Quickshell.Hyprland` for workspaces, windows or focus/close actions.

The installer adds to `~/.config/niri/config.kdl` (after backing it up):
- autostart: `spawn-sh-at-startup "qs -n"`
- binds for launcher, wallpaper switcher, lock screen and overview when those key combinations are free

Common niri configs already use some of these keys (for example `Mod+D` for rofi, `Mod+L` for `focus-column-right`, `Mod+W` for `toggle-column-tabbed-display`). The installer skips conflicting keys and prints the exact line to add. For example, to replace rofi with monoshell:

```kdl
Mod+D { spawn-sh "qs ipc call launcher toggle"; }
Mod+W { spawn-sh "qs ipc call wallpaper toggle"; }
Mod+L { spawn-sh "qs ipc call lock lock"; }
Mod+Tab { spawn-sh "qs ipc call overview toggle"; }
```

Apply the config with:

```sh
niri msg action load-config-file
```

Under niri:
- workspaces, active window title, dock focus/close/launch, overview and keybinds use niri IPC
- the power menu's logout runs `niri msg action quit --skip-confirmation`
- the wallpaper switcher and lock-screen backdrop read/persist the `swaybg` `spawn-at-startup` line in `config.kdl`
- the Settings layout row is hidden (niri has no `dwindle` layout)

## Files

- `shell.qml` — shell root + bar
- `GradientSurface.qml` — themed background rectangle with optional three-stop gradient
- `Snowfall.qml` — animated snowflake overlay used by the seasonal New Year theme
- `Launcher.qml` — launcher overlay window + New Year celebration overlay (imported by `shell.qml`)
- `WallpaperSwitcher.qml` — wallpaper picker overlay (imported by `shell.qml`)
- `LockContext.qml` — PAM authentication context for the lock screen
- `LockSurface.qml` — lock screen UI (clock, password input, wallpaper backdrop)
- `Dock*.qml` — themed automatic-hide dock (shared dock service, surfaces, item styles and menus)
- `wm_helper.py` — Hyprland/niri compositor bridge (state stream, focus/close/workspace actions)
- `wallpaper_helper.py` — read and persist the `swaybg` wallpaper for Hyprland or niri
- `keybinds_helper.py` — list/update keybinds in `hyprland.lua` or niri `config.kdl`
- `pam/password.conf` — PAM service config used by the lock screen
- `launcher_art.txt` — ASCII art shown in the launcher
- `fonts/` — bundled fonts (Departure Mono, Hasklug Nerd Font Mono, Maple Mono NF; SIL OFL 1.1), installed to `~/.local/share/fonts/` by `install.sh`
- `install.sh` — installer script (copies shell files into `~/.config/quickshell/` and adds compositor autostart/keybinds)

## Settings

Open settings from the gear button in the bar. Available options:

- **Font** — cycle between JetBrainsMono Nerd Font, Iosevka Nerd Font, Departure Mono (bundled), Hasklug Nerd Font Mono (bundled), Maple Mono NF (bundled), FiraCode Nerd Font, Hack Nerd Font, monospace
- **Clock** — show/hide clock in the bar
- **Language** — English, Ukrainian (`uk`), Polish (`pl`)
- **Theme** — Matte Black, Gruvbox Dark, Catppuccin Mocha, Rose Pine, plus the seasonal **New Year** red-green gradient palette with falling snowflakes available only from December 31 through January 5 (applies to bar, launcher, dock, lock screen, settings, power menu, wallpaper switcher). On December 31 the bar shows a live countdown to midnight, and at midnight the launcher opens a snow-filled **Happy New Year!** celebration.
- **Wallpaper colors** — (off by default) when enabled, extracts colors from the current wallpaper (ImageMagick) and applies them to bar, launcher, wallpaper switcher, settings, and power menu. Under niri the current wallpaper is read from `~/.config/niri/config.kdl`.

> **WARNING:** Don't use the Wallpaper colors feature with dark wallpapers applied — it may look awful. Use it only on bright/colored wallpapers.

Settings are saved to:

```text
~/.config/quickshell/monoshell.json
```

## Notes

- Power menu is a built-in Quickshell overlay (no zenity/GNOME dependency).
- The launcher reads desktop entries via `DesktopEntries` and launches terminal apps in `kitty`.
- Wallpaper switcher expects wallpapers in `~/Pictures/Wallpapers` (`jpg/jpeg/png/webp`) and uses `swaybg`.
- The layout switch is Hyprland-only; niri has no dwindle layout.
- Quickshell hot-reloads QML on change; to restart manually: `pkill -x qs; qs -n &`
