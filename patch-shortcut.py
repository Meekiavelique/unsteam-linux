#!/usr/bin/env python3
import sys, glob, os, struct, argparse, shutil

def parse_map(b, i):
    out = {}
    while True:
        t = b[i]; i += 1
        if t == 0x08:
            return out, i
        j = b.index(0, i)
        key = b[i:j].decode('utf-8', 'replace')
        i = j + 1
        if t == 0x00:
            v, i = parse_map(b, i)
        elif t == 0x01:
            j = b.index(0, i)
            v = b[i:j].decode('utf-8', 'replace')
            i = j + 1
        elif t == 0x02:
            v = struct.unpack('<i', b[i:i+4])[0]
            i += 4
        else:
            raise ValueError("bad type %d" % t)
        out[key] = (t, v, i)
    return out, i

def find_vdf():
    hits = glob.glob(os.path.expanduser('~/.local/share/Steam/userdata/*/config/shortcuts.vdf'))
    if not hits:
        sys.exit("shortcuts.vdf not found; pass --vdf")
    return hits[0]

def find_shortcut(root, name, win64):
    for k, (t, v, _) in root.items():
        if t != 0x00 or not isinstance(v, dict):
            continue
        an = v.get('AppName')
        exe = v.get('Exe')
        if name and an and an[1] == name:
            return k
        if win64 and exe and win64 in exe[1] and 'unsteam_loader64.exe' in exe[1]:
            return k
    return None

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--name', help='exact AppName of the shortcut')
    ap.add_argument('--win64', help='Win64 path substring to match the Exe')
    ap.add_argument('--vdf', help='path to shortcuts.vdf (auto-detected if omitted)')
    a = ap.parse_args()

    vdf = a.vdf or find_vdf()
    d = open(vdf, 'rb').read()

    j = d.index(0, 1)
    root, _ = parse_map(d, j + 1)

    target = find_shortcut(root, a.name, a.win64)
    if target is None:
        sys.exit("no matching shortcut found (try --name or --win64)")

    OLD, NEW = b'unsteam_loader64.exe', b'unsteam_launcher.exe'
    assert len(OLD) == len(NEW)

    exe_t, exe_val, exe_end = root[target][1]['Exe']
    b = exe_val.encode('utf-8')
    start = exe_end - 1 - len(b)
    assert d[start:start+len(b)] == b

    newb = b.replace(OLD, NEW)
    assert len(newb) == len(b)

    shutil.copy(vdf, vdf + '.bak')
    d = d[:start] + newb + d[start+len(b):]
    open(vdf, 'wb').write(d)

    print("patched shortcut index %s -> %s (backup: %s.bak)" % (target, newb.decode(), vdf))

if __name__ == '__main__':
    main()