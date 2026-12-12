# monoshell

A minimal monochrome Quickshell shell for Hyprland (Wayland).

Includes:
- **Top bar** (`shell.qml`) — workspaces, active window title, clock, volume (PipeWire), battery (auto-hidden on desktops), system tray, and a small power menu.
- **App launcher** (`Launcher.qml`) — rofi-style centered overlay with fuzzy/subsequence filtering, keyboard navigation, and IPC toggle (`qs ipc call launcher toggle`).

## Preview

Monochrome palette (near-black background, white/gray text), `Iosevka Nerd Font` / `JetBrainsMono Nerd Font`, thin borders. The launcher shows a small ASCII skyline (`launcher_art.txt`) on the left panel.

## Dependencies

- [Quickshell](https://quickshell.org/) (tested on 0.3.x)
- Hyprland (workspace/window integration uses `Quickshell.Hyprland` + Hyprland IPC)
- PipeWire + WirePlumber (`wpctl`) for volume control
- A Nerd Font (e.g. `ttf-jetbrains-mono-nerd` / `ttf-iosevka-nerd`)
- `zenity` (power menu action dialog)
- `kitty` (used to launch terminal apps from the launcher)

Arch Linux:

```sh
sudo pacman -S --needed quickshell pipewire wireplumber zenity kitty ttf-jetbrains-mono-nerd
```

## Install

Clone the repo:

```sh
git clone https://github.com/oleksandr2-cpu/monoshell.git
cd monoshell
```

Run it directly (no install needed):

```sh
qs -p .
```

Or install it as your Quickshell config:

```sh
mkdir -p ~/.config/quickshell
cp shell.qml Launcher.qml launcher_art.txt ~/.config/quickshell/
qs -n
```

To update later:

```sh
cd monoshell
git pull
cp shell.qml Launcher.qml launcher_art.txt ~/.config/quickshell/
```

## Hyprland setup

Autostart the bar/launcher (in `~/.config/hypr/hyprland.lua`):

```lua
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -n")
end)
```

Bind a key to toggle the launcher:

```lua
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
```

Reload Hyprland config after changes:

```sh
hyprctl reload
```

## Files

- `shell.qml` — shell root + bar
- `Launcher.qml` — launcher overlay window (imported by `shell.qml`)
- `launcher_art.txt` — ASCII art shown in the launcher

## Notes

- Power menu uses `zenity` for a confirm/action dialog (xdg popups can't attach to layer-shell panels).
- The launcher reads desktop entries via `DesktopEntries` and launches terminal apps in `kitty`.
- Quickshell hot-reloads QML on change; to restart manually: `pkill -x qs; qs -n &`
