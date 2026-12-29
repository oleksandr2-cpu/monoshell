#!/usr/bin/env python3
"""Compositor bridge for monoshell.

Supports Hyprland (hyprctl + Lua IPC socket) and niri (NIRI_SOCKET JSON IPC).

Subcommands:
  watch                  Stream one JSON state object per line on changes
  state                  Print one JSON state object and exit
  focus-window <id>      Focus a window (Hyprland address or niri window id)
  close-window <id>      Close a window
  focus-workspace <ref>  Focus a workspace (Hyprland id or niri index/name)

State shape:
  {"compositor": "hyprland"|"niri",
   "active": "<window key>",
   "clients": {"<key>": {"c": class, "f": fullscreen, "w": workspace id,
                          "wn": workspace name, "p": pid, "t": title}},
   "workspaces": [{"key", "id", "idx", "name", "label", "focused", "urgent",
                   "windowCount", "output", "ref"}]}
"""

import json
import os
import select
import socket
import subprocess
import sys
import time


def runtime_dir():
    return os.environ.get("XDG_RUNTIME_DIR") or ("/run/user/%d" % os.getuid())


def hypr_sig():
    return os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") or ""


def hypr_sock(name):
    return os.path.join(runtime_dir(), "hypr", hypr_sig(), name)


def detect_backend():
    niri_sock = os.environ.get("NIRI_SOCKET") or ""
    hypr = hypr_sig()
    if niri_sock and os.path.exists(niri_sock):
        return "niri"
    if hypr and os.path.exists(hypr_sock(".socket2.sock")):
        return "hyprland"
    if niri_sock:
        return "niri"
    if hypr:
        return "hyprland"
    return None


# ── Hyprland ────────────────────────────────────────────────────────────────

def hypr_json(*args):
    p = subprocess.run(["hyprctl", "-j", *args], capture_output=True, text=True, timeout=3)
    try:
        return json.loads(p.stdout or "null")
    except Exception:
        return None


def hypr_addr(a):
    return str(a or "").lower().replace("0x", "")


def hypr_state():
    clients_raw = hypr_json("clients") or []
    ws_raw = hypr_json("workspaces") or []
    active_ws = hypr_json("activeworkspace") or {}
    active_win = hypr_json("activewindow") or {}

    clients = {}
    counts = {}
    for c in clients_raw:
        if not c or not c.get("mapped") or c.get("hidden"):
            continue
        key = hypr_addr(c.get("address"))
        if not key:
            continue
        ws = c.get("workspace") or {}
        wid = ws.get("id", 0) or 0
        clients[key] = {
            "c": c.get("class") or "",
            "f": 1 if c.get("fullscreen") else 0,
            "w": wid,
            "wn": ws.get("name") or "",
            "p": c.get("pid", 0) or 0,
            "t": c.get("title") or "",
        }
        counts[wid] = counts.get(wid, 0) + 1

    active = hypr_addr(active_win.get("address")) if isinstance(active_win, dict) else ""
    focused_ws = active_ws.get("id") if isinstance(active_ws, dict) else None
    if focused_ws is None and isinstance(active_win, dict):
        focused_ws = (active_win.get("workspace") or {}).get("id")

    workspaces = []
    for w in ws_raw or []:
        wid = w.get("id", 0) or 0
        if wid <= 0:  # hide special workspaces, like the previous bar model
            continue
        workspaces.append({
            "key": wid,
            "id": wid,
            "idx": wid,
            "name": w.get("name") or str(wid),
            "label": str(wid),
            "focused": wid == focused_ws,
            "urgent": bool(w.get("urgent", False)),
            "windowCount": counts.get(wid, w.get("windows", 0) or 0),
            "output": w.get("monitor") or "",
            "ref": str(wid),
        })
    workspaces.sort(key=lambda w: w["id"])
    return {"compositor": "hyprland", "active": active, "clients": clients, "workspaces": workspaces}


def hypr_dispatch(msg):
    path = hypr_sock(".socket.sock")
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(2.0)
    s.connect(path)
    s.sendall(msg.encode())
    try:
        s.recv(4096)
    except Exception:
        pass
    s.close()


# ── niri ────────────────────────────────────────────────────────────────────

def niri_request(req, timeout=2.0):
    path = os.environ.get("NIRI_SOCKET") or ""
    if not path:
        raise RuntimeError("NIRI_SOCKET is not set")
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(timeout)
    s.connect(path)
    s.sendall(('"' + req + '"').encode() + b"\n")
    buf = b""
    while b"\n" not in buf:
        chunk = s.recv(65536)
        if not chunk:
            break
        buf += chunk
    s.close()
    data = json.loads(buf.split(b"\n", 1)[0].decode())
    if isinstance(data, dict) and "Ok" in data:
        ok = data["Ok"]
        if isinstance(ok, dict) and len(ok) == 1:
            return next(iter(ok.values()))
        return ok
    raise RuntimeError("niri IPC error: %s" % (data,))


def niri_state():
    workspaces_raw = niri_request("Workspaces") or []
    windows_raw = niri_request("Windows") or []

    ws_by_id = {w.get("id"): w for w in workspaces_raw if isinstance(w, dict)}
    clients = {}
    counts = {}
    active = ""
    for w in windows_raw:
        if not isinstance(w, dict):
            continue
        wid = w.get("id")
        if wid is None:
            continue
        key = str(wid)
        ws = ws_by_id.get(w.get("workspace_id")) or {}
        clients[key] = {
            "c": w.get("app_id") or "",
            "f": 0,
            "w": w.get("workspace_id") or 0,
            "wn": ws.get("name") or (str(ws.get("idx", "")) if ws else ""),
            "p": w.get("pid") or 0,
            "t": w.get("title") or "",
        }
        wswid = w.get("workspace_id")
        counts[wswid] = counts.get(wswid, 0) + 1
        if w.get("is_focused"):
            active = key

    focused_ws = next((w for w in workspaces_raw if w.get("is_focused")), None)
    if focused_ws is None:
        focused_ws = next((w for w in workspaces_raw if w.get("is_active")), None)
    focused_output = focused_ws.get("output") if focused_ws else None

    workspaces = []
    for w in workspaces_raw:
        if not isinstance(w, dict):
            continue
        if focused_output is not None and w.get("output") != focused_output:
            continue
        idx = w.get("idx", 0) or 0
        wid = w.get("id", 0)
        label = str(idx if idx else wid)
        name = w.get("name")
        workspaces.append({
            "key": wid,
            "id": idx if idx else wid,
            "idx": idx,
            "name": name or label,
            "label": label,
            "focused": bool(w.get("is_focused")),
            "urgent": bool(w.get("is_urgent")),
            "windowCount": counts.get(wid, 0),
            "output": w.get("output") or "",
            "ref": str(idx) if idx else (name or str(wid)),
        })
    workspaces.sort(key=lambda w: (w["idx"], w["key"]))
    return {"compositor": "niri", "active": active, "clients": clients, "workspaces": workspaces}


def niri_action(*args):
    subprocess.run(["niri", "msg", "action", *args], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


# ── streaming watchers ──────────────────────────────────────────────────────

def emit_state(backend):
    try:
        state = hypr_state() if backend == "hyprland" else niri_state()
        sys.stdout.write(json.dumps(state, ensure_ascii=False) + "\n")
        sys.stdout.flush()
    except Exception as e:
        sys.stderr.write("wm_helper: state error: %s\n" % e)
        sys.stderr.flush()


def watch_hyprland():
    path = hypr_sock(".socket2.sock")
    while True:
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.settimeout(5.0)
            s.connect(path)
            s.settimeout(None)
            emit_state("hyprland")
            buf = b""
            pending = False
            deadline = 0.0
            while True:
                timeout = max(0.0, deadline - time.monotonic()) if pending else None
                r, _, _ = select.select([s], [], [], timeout)
                if r:
                    data = s.recv(65536)
                    if not data:
                        break
                    buf += data
                    while b"\n" in buf:
                        line, buf = buf.split(b"\n", 1)
                        if line.strip():
                            pending = True
                            deadline = time.monotonic() + 0.04
                elif pending:
                    emit_state("hyprland")
                    pending = False
            s.close()
        except Exception as e:
            sys.stderr.write("wm_helper: hyprland watch: %s\n" % e)
            sys.stderr.flush()
        time.sleep(1.0)


def watch_niri():
    path = os.environ.get("NIRI_SOCKET") or ""
    ignored = {"KeyboardLayoutsChanged", "OverviewOpenedOrClosed", "ConfigLoaded"}
    while True:
        try:
            if not path:
                raise RuntimeError("NIRI_SOCKET is not set")
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.connect(path)
            s.sendall(b'"EventStream"\n')
            emit_state("niri")
            buf = b""
            pending = False
            deadline = 0.0
            while True:
                timeout = max(0.0, deadline - time.monotonic()) if pending else None
                r, _, _ = select.select([s], [], [], timeout)
                if r:
                    data = s.recv(65536)
                    if not data:
                        break
                    buf += data
                    while b"\n" in buf:
                        line, buf = buf.split(b"\n", 1)
                        if not line.strip():
                            continue
                        try:
                            ev = json.loads(line)
                        except Exception:
                            continue
                        if isinstance(ev, dict):
                            name = next(iter(ev), "")
                            if name == "Ok" and ev.get("Ok") == "Handled":
                                continue
                            if name in ignored:
                                continue
                        pending = True
                        deadline = time.monotonic() + 0.03
                elif pending:
                    emit_state("niri")
                    pending = False
            s.close()
        except Exception as e:
            sys.stderr.write("wm_helper: niri watch: %s\n" % e)
            sys.stderr.flush()
        time.sleep(1.0)


# ── actions ─────────────────────────────────────────────────────────────────

def action_focus_window(target):
    backend = detect_backend()
    if backend == "niri":
        niri_action("focus-window", "--id", str(target))
        return
    addr = str(target)
    if not addr.startswith("0x"):
        addr = "0x" + addr
    hypr_dispatch('dispatch hl.dsp.focus({window = "address:%s"})' % addr)


def action_close_window(target):
    backend = detect_backend()
    if backend == "niri":
        niri_action("close-window", "--id", str(target))
        return
    addr = str(target)
    if not addr.startswith("0x"):
        addr = "0x" + addr
    hypr_dispatch('dispatch hl.dsp.window.close({window = "address:%s"})' % addr)


def action_focus_workspace(ref):
    backend = detect_backend()
    if backend == "niri":
        niri_action("focus-workspace", str(ref))
        return
    ws = str(ref)
    ws_lit = ws if ws.lstrip("-").isdigit() else json.dumps(ws)
    hypr_dispatch("dispatch hl.dsp.focus({workspace = %s})" % ws_lit)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "watch"
    if cmd == "watch":
        backend = detect_backend()
        if backend == "niri":
            watch_niri()
        elif backend == "hyprland":
            watch_hyprland()
        else:
            sys.stderr.write("wm_helper: no supported compositor detected\n")
            sys.stderr.flush()
            sys.exit(1)
    elif cmd == "state":
        backend = detect_backend()
        if backend == "niri":
            state = niri_state()
        elif backend == "hyprland":
            state = hypr_state()
        else:
            sys.stderr.write("wm_helper: no supported compositor detected\n")
            sys.exit(1)
        print(json.dumps(state, ensure_ascii=False))
    elif cmd == "focus-window":
        if len(sys.argv) > 2:
            action_focus_window(sys.argv[2])
    elif cmd == "close-window":
        if len(sys.argv) > 2:
            action_close_window(sys.argv[2])
    elif cmd == "focus-workspace":
        if len(sys.argv) > 2:
            action_focus_workspace(sys.argv[2])
    else:
        sys.stderr.write("usage: wm_helper.py [watch|state|focus-window ID|close-window ID|focus-workspace REF]\n")
        sys.exit(2)


if __name__ == "__main__":
    main()
