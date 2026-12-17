#!/usr/bin/env python3
import json, os, re, sys

CFG = os.path.expanduser("~/.config/hypr/hyprland.lua")

def read():
    if not os.path.exists(CFG):
        return ""
    return open(CFG).read()

def parse_binds(text):
    binds = []
    i = 0
    n = len(text)
    while i < n:
        m = re.search(r'\bhl\.bind\s*\(', text[i:])
        if not m:
            break
        start = i + m.start()
        # find matching paren
        depth = 0
        j = i + m.end() - 1
        in_str = None
        esc = False
        while j < n:
            ch = text[j]
            if in_str:
                if esc:
                    esc = False
                elif ch == '\\':
                    esc = True
                elif ch == in_str:
                    in_str = None
            else:
                if ch in ('"', "'"):
                    in_str = ch
                elif ch == '(':
                    depth += 1
                elif ch == ')':
                    depth -= 1
                    if depth == 0:
                        end = j + 1
                        block = text[start:end]
                        binds.append(make_bind(block, start, end))
                        i = end
                        break
            j += 1
        else:
            break
    return binds

def make_bind(block, start, end):
    # try to extract key and action display
    key = extract_key(block)
    action = extract_action(block)
    return {"key": key, "action": action, "block": block, "start": start, "end": end}

def extract_key(block):
    # mainMod .. " + D" or mainMod .. " + SHIFT + left" etc
    m = re.search(r'mainMod\s*\.\.\s*"([^"]+)"', block)
    if m:
        return ("Super" + m.group(1)).replace("  ", " ").strip()
    # plain string key like "XF86AudioNext"
    m = re.search(r'hl\.bind\s*\(\s*"([^"]+)"', block)
    if m:
        return m.group(1)
    # variable key (loop) like mainMod .. " + " .. key
    m = re.search(r'mainMod\s*\.\.\s*"([^"]+)"\s*\.\.\s*(\w+)', block)
    if m:
        return ("Super" + m.group(1) + m.group(2)).strip()
    return "?"

def extract_action(block):
    # grab second arg roughly
    m = re.search(r'hl\.dsp\.(exec_cmd|window\.close|window\.float|window\.pseudo|window\.drag|window\.resize|window\.move|focus|layout|workspace\.toggle_special)\s*\(', block)
    if m:
        name = m.group(1)
        # try to get inner string
        m2 = re.search(r'hl\.dsp\.' + re.escape(name) + r'\s*\((.*?)\)\s*\)?\s*(?:,|\))', block, re.S)
        if m2:
            inner = re.sub(r'\s+', ' ', m2.group(1)).strip()
            if len(inner) > 60: inner = inner[:57] + '...'
            return name + '(' + inner + ')'
        return name
    # fallback
    m = re.search(r',\s*(hl\.dsp\.[^\n]+)', block)
    if m:
        s = re.sub(r'\s+', ' ', m.group(1)).strip()
        if len(s) > 70: s = s[:67] + '...'
        return s
    return block[:60]

def cmd_list():
    text = read()
    binds = parse_binds(text)
    # don't expose internal start/end to UI, but keep block for replacement
    out = []
    for b in binds:
        out.append({"key": b["key"], "action": b["action"], "block": b["block"]})
    print(json.dumps(out, ensure_ascii=False))

def normalize_new_key(new_key):
    # input like "Super+D" or "Super+Shift+S" or "XF86AudioNext"
    parts = [p.strip() for p in new_key.split('+') if p.strip()]
    return parts

def replace_key_in_block(block, new_key):
    parts = normalize_new_key(new_key)
    has_super = any(p.lower() in ('super','mainmod','mod') for p in parts)
    rest = [p for p in parts if p.lower() not in ('super','mainmod','mod')]
    # normalize rest tokens
    norm = []
    for p in rest:
        l = p.lower()
        if l == 'ctrl' or l == 'control': norm.append('CTRL')
        elif l == 'alt': norm.append('ALT')
        elif l == 'shift': norm.append('SHIFT')
        elif len(p) == 1: norm.append(p.upper())
        else:
            # keep common names as-is but capitalize first
            norm.append(p if p.startswith('XF86') else (p.upper() if l in ('return','enter','tab','space','escape','backspace','left','right','up','down') else p))
    # nicer names
    pretty = []
    for p in norm:
        if p in ('RETURN','ENTER'): pretty.append('Return')
        elif p == 'SPACE': pretty.append('Space')
        elif p == 'ESCAPE': pretty.append('Escape')
        elif p == 'TAB': pretty.append('Tab')
        elif p == 'BACKSPACE': pretty.append('BackSpace')
        else: pretty.append(p)

    if has_super:
        key_expr = 'mainMod .. " + ' + ' + '.join(pretty) + '"'
    else:
        # plain string key
        if len(pretty) == 1:
            key_expr = '"' + pretty[0] + '"'
        else:
            key_expr = '"' + '+'.join(pretty) + '"'

    # replace mainMod .. "..." pattern
    new_block, n = re.subn(r'mainMod\s*\.\.\s*"[^"]*"(?:\s*\.\.\s*\w+)?', key_expr, block, count=1)
    if n > 0:
        return new_block
    # replace plain string first arg
    new_block, n = re.subn(r'(hl\.bind\s*\(\s*)"[^"]+"', r'\1' + key_expr, block, count=1)
    if n > 0:
        return new_block
    return block

def cmd_update():
    # args: old_block_b64? easier via stdin json: {oldBlock, newKey}
    payload = json.loads(sys.stdin.read())
    old_block = payload.get('oldBlock','')
    new_key = payload.get('newKey','')
    if not old_block or not new_key:
        print(json.dumps({"ok": False, "error": "missing"}))
        return
    text = read()
    if old_block not in text:
        print(json.dumps({"ok": False, "error": "not found"}))
        return
    new_block = replace_key_in_block(old_block, new_key)
    if new_block == old_block:
        print(json.dumps({"ok": False, "error": "no change"}))
        return
    # replace only first occurrence
    new_text = text.replace(old_block, new_block, 1)
    open(CFG,'w').write(new_text)
    print(json.dumps({"ok": True, "newBlock": new_block}))

if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'list'
    if cmd == 'list':
        cmd_list()
    elif cmd == 'update':
        cmd_update()
    else:
        print('unknown', file=sys.stderr)
        sys.exit(1)
