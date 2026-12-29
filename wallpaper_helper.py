#!/usr/bin/env python3
"""Read and persist the current wallpaper for Hyprland and niri.

Usage:
  wallpaper_helper.py get          Print the configured wallpaper path
  wallpaper_helper.py set <path>   Apply the wallpaper with swaybg and persist it
                                   (Hyprland: hyprland.lua, niri: config.kdl)
"""

import json
import os
import re
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
HYPR_CFG = os.path.join(HOME, ".config", "hypr", "hyprland.lua")
NIRI_CFG = os.path.join(HOME, ".config", "niri", "config.kdl")


def backend():
    niri_sock = os.environ.get("NIRI_SOCKET") or ""
    hypr = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") or ""
    if niri_sock and os.path.exists(niri_sock):
        return "niri"
    if hypr:
        return "hyprland"
    if niri_sock:
        return "niri"
    return "hyprland"


def _read(path):
    try:
        return open(path, encoding="utf-8").read()
    except OSError:
        return ""


def hypr_get():
    text = _read(HYPR_CFG)
    m = re.search(r'swaybg\s+-i\s+([^ "\'\n]+)', text)
    if not m:
        return ""
    return os.path.expanduser(m.group(1))


def niri_get():
    text = _read(NIRI_CFG)
    for line in text.splitlines():
        s = line.strip()
        if not s or s.startswith("//"):
            continue
        if "spawn-at-startup" not in s or "swaybg" not in s:
            continue
        m = re.search(r'"-i"\s+"((?:[^"\\]|\\.)*)"', line)
        if not m:
            m = re.search(r'-i\s+"((?:[^"\\]|\\.)*)"', line)
        if not m:
            m = re.search(r'-i\s+(\S+)', line)
        if not m:
            continue
        p = m.group(1)
        if m.re is not None and m.group(0) != m.group(1):
            p = p.replace('\\"', '"').replace("\\\\", "\\")
        return os.path.expanduser(p)
    return ""


def _kdl_quote(value):
    return json.dumps(value)


def hypr_set(path):
    text = _read(HYPR_CFG)
    replacement = "swaybg -i " + path + " -m fill"
    new_text, n = re.subn(r'swaybg\s+-i\s+[^"\n]*', lambda _m: replacement, text, count=1)
    if n == 0:
        # No existing swaybg command: schedule one at startup via Lua exec.
        new_text = text.rstrip("\n") + '\nhl.exec_cmd("swaybg -i ' + path + ' -m fill")\n'
    open(HYPR_CFG, "w", encoding="utf-8").write(new_text)


def niri_set(path):
    text = _read(NIRI_CFG)
    line = 'spawn-at-startup "swaybg" "-i" ' + _kdl_quote(path) + ' "-m" "fill"'
    lines = text.splitlines()
    changed = False
    for i, ln in enumerate(lines):
        s = ln.strip()
        if s.startswith("//"):
            continue
        if re.match(r'^spawn-at-startup\s+"swaybg"(\s|$)', s):
            indent = ln[: len(ln) - len(ln.lstrip())]
            lines[i] = indent + line
            changed = True
            break
    if not changed:
        if lines and lines[-1].strip() != "":
            lines.append("")
        lines.append(line)
    open(NIRI_CFG, "w", encoding="utf-8").write("\n".join(lines) + "\n")


def set_wallpaper(raw_path):
    path = os.path.abspath(os.path.expanduser(raw_path))
    if backend() == "niri":
        niri_set(path)
    else:
        hypr_set(path)
    subprocess.run(["pkill", "-x", "swaybg"], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.05)
    try:
        subprocess.Popen(["swaybg", "-i", path, "-m", "fill"],
                         stdin=subprocess.DEVNULL,
                         stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL,
                         start_new_session=True)
    except OSError as e:
        sys.stderr.write("wallpaper_helper: unable to start swaybg: %s\n" % e)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "get"
    if cmd == "get":
        p = niri_get() if backend() == "niri" else hypr_get()
        if p:
            print(p)
    elif cmd == "set":
        if len(sys.argv) > 2:
            set_wallpaper(sys.argv[2])
    else:
        sys.stderr.write("usage: wallpaper_helper.py [get|set PATH]\n")
        sys.exit(2)


if __name__ == "__main__":
    main()
