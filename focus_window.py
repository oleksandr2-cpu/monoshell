#!/usr/bin/env python3
import os, socket, sys

addr = sys.argv[1] if len(sys.argv) > 1 else ""
if not addr:
    raise SystemExit(0)

# Hyprland expects address like 0x...
if not addr.startswith("0x"):
    addr = "0x" + addr

sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
rt = os.environ.get("XDG_RUNTIME_DIR")
path = f"{rt}/hypr/{sig}/.socket.sock"

s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.connect(path)
msg = f'dispatch hl.dsp.focus({{window = "address:{addr}"}})'
s.sendall(msg.encode())
try:
    s.recv(4096)
except Exception:
    pass
s.close()
