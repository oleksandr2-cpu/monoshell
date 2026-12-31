#!/usr/bin/env bash
set -euo pipefail

# monoshell installer
# Copies the Quickshell shell files into ~/.config/quickshell.

SRC_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DEST_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
FILES=(shell.qml GradientSurface.qml Snowfall.qml Launcher.qml WallpaperSwitcher.qml LockContext.qml LockSurface.qml DockTheme.qml DockService.qml DockSurface.qml DockBand.qml DockItem.qml DockItemChrome.qml DockBackdrop.qml DockMenu.qml DockMenuOverlay.qml launcher_art.txt keybinds_helper.py wm_helper.py wallpaper_helper.py bar_icon.png)
BACKUP_DIR="$DEST_DIR/backup-$(date +%Y%m%d-%H%M%S)"

for f in "${FILES[@]}"; do
  if [[ ! -f "$SRC_DIR/$f" ]]; then
    echo "error: missing $f in $SRC_DIR" >&2
    exit 1
  fi
done

if [[ ! -f "$SRC_DIR/pam/password.conf" ]]; then
  echo "error: missing pam/password.conf in $SRC_DIR" >&2
  exit 1
fi

for font in DepartureMono-Regular.otf HasklugNerdFontMono-Regular.otf MapleMono-NF-Regular.ttf; do
  if [[ ! -f "$SRC_DIR/fonts/$font" ]]; then
    echo "error: missing fonts/$font in $SRC_DIR" >&2
    exit 1
  fi
done

mkdir -p "$DEST_DIR"

# Back up existing files that would be overwritten.
need_backup=0
for f in "${FILES[@]}"; do
  if [[ -e "$DEST_DIR/$f" ]]; then
    need_backup=1
    break
  fi
done

if [[ "$need_backup" -eq 1 ]]; then
  mkdir -p "$BACKUP_DIR"
  for f in "${FILES[@]}"; do
    if [[ -e "$DEST_DIR/$f" ]]; then
      cp -a "$DEST_DIR/$f" "$BACKUP_DIR/$f"
    fi
  done
  echo "Backed up existing files to: $BACKUP_DIR"
fi

for f in "${FILES[@]}"; do
  install -m 0644 "$SRC_DIR/$f" "$DEST_DIR/$f"
done

mkdir -p "$DEST_DIR/pam"
install -m 0644 "$SRC_DIR/pam/password.conf" "$DEST_DIR/pam/password.conf"

echo "Installed monoshell to: $DEST_DIR"

# Bundle the extra fonts so they are available in Settings -> Font.
FONT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
mkdir -p "$FONT_DIR"
for font in "$SRC_DIR"/fonts/*.otf "$SRC_DIR"/fonts/*.ttf; do
  [[ -e "$font" ]] || continue
  install -m 0644 "$font" "$FONT_DIR/$(basename "$font")"
done
if command -v fc-cache >/dev/null 2>&1; then
  fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true
fi
echo "Installed bundled fonts to: $FONT_DIR"

# Optional: add Hyprland autostart + keybinds.
add_hyprland_binds() {
  local lua_conf="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprland.lua"
  local conf="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprland.conf"

  if [[ -f "$lua_conf" ]]; then
    local changed=0
    if ! grep -Fq 'qs -n' "$lua_conf"; then
      cat >> "$lua_conf" <<'LUA'

-- monoshell: autostart
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -n")
end)
LUA
      echo "Added autostart (qs -n) to $lua_conf"
      changed=1
    else
      echo "Autostart already present in $lua_conf"
    fi

    if ! grep -Fq 'qs ipc call launcher toggle' "$lua_conf"; then
      cat >> "$lua_conf" <<'LUA'

-- monoshell: launcher
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
LUA
      echo "Added launcher bind (SUPER+D) to $lua_conf"
      changed=1
    else
      echo "Launcher bind already present in $lua_conf"
    fi

    if ! grep -Fq 'qs ipc call wallpaper toggle' "$lua_conf"; then
      cat >> "$lua_conf" <<'LUA'

-- monoshell: wallpaper switcher
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("qs ipc call wallpaper toggle"))
LUA
      echo "Added wallpaper bind (SUPER+W) to $lua_conf"
      changed=1
    else
      echo "Wallpaper bind already present in $lua_conf"
    fi

    if ! grep -Fq 'qs ipc call lock lock' "$lua_conf"; then
      cat >> "$lua_conf" <<'LUA'

-- monoshell: lock screen
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("qs ipc call lock lock"))
LUA
      echo "Added lock bind (SUPER+L) to $lua_conf"
      changed=1
    else
      echo "Lock bind already present in $lua_conf"
    fi

    if ! grep -Fq 'qs ipc call overview toggle' "$lua_conf"; then
      cat >> "$lua_conf" <<'LUA'

-- monoshell: overview
hl.bind(mainMod .. " + TAB", hl.dsp.exec_cmd("qs ipc call overview toggle"))
LUA
      echo "Added overview bind (SUPER+TAB) to $lua_conf"
      changed=1
    else
      echo "Overview bind already present in $lua_conf"
    fi

    if [[ "$changed" -eq 1 ]]; then
      echo "Reload Hyprland to apply binds: hyprctl reload"
    fi
    return
  fi

  if [[ -f "$conf" ]]; then
    local changed=0
    if ! grep -Fq 'qs -n' "$conf"; then
      cat >> "$conf" <<'CONF'

# monoshell: autostart
exec-once = qs -n
CONF
      echo "Added autostart (qs -n) to $conf"
      changed=1
    else
      echo "Autostart already present in $conf"
    fi

    if ! grep -Fq 'qs ipc call launcher toggle' "$conf"; then
      cat >> "$conf" <<'CONF'

# monoshell: launcher
bind = $mainMod, D, exec, qs ipc call launcher toggle
CONF
      echo "Added launcher bind (SUPER+D) to $conf"
      changed=1
    else
      echo "Launcher bind already present in $conf"
    fi

    if ! grep -Fq 'qs ipc call wallpaper toggle' "$conf"; then
      cat >> "$conf" <<'CONF'

# monoshell: wallpaper switcher
bind = $mainMod, W, exec, qs ipc call wallpaper toggle
CONF
      echo "Added wallpaper bind (SUPER+W) to $conf"
      changed=1
    else
      echo "Wallpaper bind already present in $conf"
    fi

    if ! grep -Fq 'qs ipc call lock lock' "$conf"; then
      cat >> "$conf" <<'CONF'

# monoshell: lock screen
bind = $mainMod, L, exec, qs ipc call lock lock
CONF
      echo "Added lock bind (SUPER+L) to $conf"
      changed=1
    else
      echo "Lock bind already present in $conf"
    fi

    if [[ "$changed" -eq 1 ]]; then
      echo "Reload Hyprland to apply binds: hyprctl reload"
    fi
    return
  fi

  echo "No Hyprland config found; skipped adding keybinds."
  echo "Add manually:"
  echo "  SUPER+D -> qs ipc call launcher toggle"
  echo "  SUPER+W -> qs ipc call wallpaper toggle"
}

add_hyprland_binds

# Optional: add niri autostart + keybinds.
add_niri_binds() {
  local niri_conf="${XDG_CONFIG_HOME:-$HOME/.config}/niri/config.kdl"
  if [[ ! -f "$niri_conf" ]]; then
    echo "No niri config found; skipped adding niri keybinds."
    return
  fi
  python3 - "$niri_conf" <<'PY'
import re
import shutil
import sys
import time

path = sys.argv[1]
try:
    text = open(path, encoding="utf-8").read()
except OSError:
    sys.exit(0)

lines = text.splitlines()
changed = False

# Top-level autostart.
if "qs -n" not in text:
    if lines and lines[-1].strip() != "":
        lines.append("")
    lines += ["// monoshell: autostart", 'spawn-sh-at-startup "qs -n"']
    changed = True
    print('Added autostart (qs -n) to ' + path)
else:
    print("Autostart already present in " + path)

wanted = [
    ("Mod+D", "launcher", "qs ipc call launcher toggle"),
    ("Mod+W", "wallpaper", "qs ipc call wallpaper toggle"),
    ("Mod+L", "lock", "qs ipc call lock lock"),
    ("Mod+Tab", "overview", "qs ipc call overview toggle"),
]

start = None
for i, ln in enumerate(lines):
    if re.match(r'^\s*binds\s*\{', ln):
        start = i
        break

existing = {}
if start is not None:
    depth = 0
    for ln in lines[start:]:
        s = ln.strip()
        if not s or s.startswith("//"):
            continue
        depth += s.count("{") - s.count("}")
        if "{" in s and depth >= 1:
            tok = s.split()[0]
            existing[tok] = s
        if depth <= 0:
            break

insert_lines = []
skipped = []
added_names = []
for key, name, cmd in wanted:
    if any(cmd in ln for ln in lines):
        continue
    if key in existing:
        skipped.append((key, existing[key], cmd))
        continue
    insert_lines.append('    ' + key + ' { spawn-sh "' + cmd + '"; }')
    added_names.append(name)

if insert_lines:
    if start is None:
        if lines and lines[-1].strip() != "":
            lines.append("")
        lines += ["binds {"] + insert_lines + ["}"]
    else:
        depth = 0
        end = len(lines) - 1
        for i in range(start, len(lines)):
            s = lines[i].strip()
            if not s or s.startswith("//"):
                continue
            depth += s.count("{") - s.count("}")
            if depth <= 0:
                end = i
                break
        lines[end:end] = insert_lines
    changed = True
    print("Added niri binds for: " + ", ".join(added_names))
    print("Reload niri (niri msg action load-config-file) or log in again to apply.")

for key, line, cmd in skipped:
    print("Skipped " + key + " (already bound: " + line.strip() + ")")
    print("  Replace it manually with: " + key + ' { spawn-sh "' + cmd + '"; }')

if changed:
    backup = path + ".bak-" + time.strftime("%Y%m%d-%H%M%S")
    shutil.copy2(path, backup)
    open(path, "w", encoding="utf-8").write("\n".join(lines) + "\n")
    print("Backed up niri config to " + backup)
PY
}

add_niri_binds

echo
echo "Run:"
echo "  qs -n"
