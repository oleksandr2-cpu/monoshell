#!/usr/bin/env python3
import json, os, socket, subprocess, sys

mode = sys.argv[1] if len(sys.argv) > 1 else "floating"

sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
rt = os.environ.get("XDG_RUNTIME_DIR")
sock_path = f"{rt}/hypr/{sig}/.socket.sock"

def send(msg):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(sock_path)
    s.sendall(msg.encode())
    try:
        s.recv(4096)
    except Exception:
        pass
    s.close()

try:
    out = subprocess.check_output(["hyprctl", "clients", "-j"], text=True)
    clients = json.loads(out)
except Exception:
    clients = []

want_float = mode == "floating"

for c in clients:
    addr = c.get("address")
    floating = bool(c.get("floating", False))
    mapped = bool(c.get("mapped", False))
    hidden = bool(c.get("hidden", False))
    if not addr or not mapped or hidden:
        continue
    if want_float != floating:
        send(f'dispatch hl.dsp.focus({{window = "address:{addr}"}})')
        send('dispatch hl.dsp.window.float({action = "toggle"})')
