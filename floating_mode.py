#!/usr/bin/env python3
import json, os, socket, subprocess, sys, time

mode = sys.argv[1] if len(sys.argv) > 1 else "floating"
no_restore = (len(sys.argv) > 2 and sys.argv[2] == "auto")

log = "/tmp/opencode/floating_mode.log"
try:
    with open(log, "a") as f:
        f.write(f"\n{time.time()} mode={mode}\n")
except Exception:
    pass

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
except Exception as e:
    try:
        with open(log, "a") as f: f.write(f"  err clients: {e}\n")
    except Exception:
        pass
    clients = []

want_float = mode == "floating"
count = 0

# remember focused window
focused = None
try:
    focused = json.loads(subprocess.check_output(["hyprctl", "activewindow", "-j"], text=True)).get("address")
except Exception:
    pass

for c in clients:
    addr = c.get("address")
    floating = bool(c.get("floating", False))
    mapped = bool(c.get("mapped", False))
    hidden = bool(c.get("hidden", False))
    if not addr or not mapped or hidden:
        continue
    if want_float != floating:
        send(f'dispatch hl.dsp.focus({{window = "address:{addr}"}})')
        time.sleep(0.02)
        val = "true" if want_float else "false"
        send(f'dispatch hl.dsp.window.float({{action = "set", floating = {val}}})')
        count += 1
        time.sleep(0.05)

# restore focus (skip in auto mode so newly opened windows keep focus)
if focused and not no_restore:
    try:
        send(f'dispatch hl.dsp.focus({{window = "address:{focused}"}})')
    except Exception:
        pass

try:
    with open(log, "a") as f:
        f.write(f"  toggled={count} total={len(clients)}\n")
except Exception:
    pass
