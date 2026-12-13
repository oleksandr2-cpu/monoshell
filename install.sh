#!/usr/bin/env bash
set -euo pipefail

# monoshell installer
# Copies the Quickshell shell files into ~/.config/quickshell.

SRC_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DEST_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
FILES=(shell.qml Launcher.qml WallpaperSwitcher.qml launcher_art.txt)
BACKUP_DIR="$DEST_DIR/backup-$(date +%Y%m%d-%H%M%S)"

for f in "${FILES[@]}"; do
  if [[ ! -f "$SRC_DIR/$f" ]]; then
    echo "error: missing $f in $SRC_DIR" >&2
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

echo "Installed monoshell to: $DEST_DIR"
echo
echo "Run:"
echo "  qs -n"
echo
echo "Hyprland autostart (~/.config/hypr/hyprland.lua):"
echo "  hl.on(\"hyprland.start\", function()"
echo "    hl.exec_cmd(\"qs -n\")"
echo "  end)"
echo
echo "Launcher bind:"
echo "  hl.bind(mainMod .. \" + D\", hl.dsp.exec_cmd(\"qs ipc call launcher toggle\"))"
