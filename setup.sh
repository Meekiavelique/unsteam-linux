#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
STEAM_ROOT="${STEAM_ROOT:-$HOME/.local/share/Steam}"
[ -d "$STEAM_ROOT" ] || STEAM_ROOT="$HOME/.steam/steam"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
die()  { printf '\033[31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

install_deps() {
    local pkgs=()
    command -v x86_64-w64-mingw32-gcc >/dev/null || pkgs+=(mingw)
    command -v python3                 >/dev/null || pkgs+=(python)
    [ ${#pkgs[@]} -eq 0 ] && return

    bold "Installing dependencies: ${pkgs[*]}"
    if   command -v pacman >/dev/null; then sudo pacman -S --needed --noconfirm mingw-w64-gcc python
    elif command -v apt    >/dev/null; then sudo apt update && sudo apt install -y gcc-mingw-w64-x86-64 python3
    elif command -v dnf    >/dev/null; then sudo dnf install -y mingw64-gcc python3
    else die "Install mingw-w64 + python3 manually, then re-run."
    fi
}

scan_games() {
    python3 - "$STEAM_ROOT" <<'PY'
import sys, glob, os, struct

root = sys.argv[1]

def parse_map(b, i):
    o = {}
    while True:
        t = b[i]; i += 1
        if t == 0x08:
            return o, i
        j = b.index(0, i); k = b[i:j].decode('utf-8', 'replace'); i = j + 1
        if   t == 0: v, i = parse_map(b, i)
        elif t == 1: j = b.index(0, i); v = b[i:j].decode('utf-8', 'replace'); i = j + 1
        elif t == 2: v = struct.unpack('<i', b[i:i+4])[0]; i += 4
        else: return o, i
        o[k] = v
    return o, i

for vdf in glob.glob(os.path.join(root, 'userdata', '*', 'config', 'shortcuts.vdf')):
    try:
        d = open(vdf, 'rb').read()
        j = d.index(0, 1)
        root_map, _ = parse_map(d, j + 1)
    except Exception:
        continue

    for _, e in root_map.items():
        if not isinstance(e, dict):
            continue
        exe = (e.get('Exe') or '').strip('"')
        if 'unsteam_loader64' not in exe.lower():
            continue

        win64 = os.path.dirname(exe).replace('\\', '/')
        if win64[1:3] == ':/':
            win64 = win64[2:]

        name = e.get('AppName') or ''
        if (not name) or name.lower().endswith('.exe'):
            parts = [p for p in win64.split('/') if p]
            try:
                bi = [p.lower() for p in parts].index('binaries')
                name = parts[bi-2] if bi >= 2 else parts[bi-1]
            except ValueError:
                name = parts[-1] if parts else win64

        appid = e.get('appid')
        appid = (appid & 0xffffffff) if isinstance(appid, int) else ''
        print('%s\t%s\t%s' % (appid, name, win64))
PY
}

run_one() {
    IFS=$'\t' read -r appid name win64 <<<"$1"
    bold "-> $name"

    local args=(--win64 "$win64")
    if [ -n "$appid" ] && [ -d "$STEAM_ROOT/steamapps/compatdata/$appid/pfx" ]; then
        args+=(--appid "$appid")
    else
        local p
        p="$(ls -dt "$STEAM_ROOT"/steamapps/compatdata/*/pfx 2>/dev/null | head -1)"
        [ -n "$p" ] && args+=(--prefix "$p")
    fi

    STEAM_ROOT="$STEAM_ROOT" bash "$HERE/install.sh" "${args[@]}" \
        || echo "   (skipped: launch '$name' via Steam once so Proton builds its prefix, then re-run)"
}

install_deps

bold "Scanning Steam for unsteam games..."
mapfile -t GAMES < <(scan_games)

if [ ${#GAMES[@]} -eq 0 ]; then
    bold "No unsteam games found in Steam shortcuts."
    read -rp "Enter the game's ...\Binaries\Win64 path manually (or Ctrl-C to quit): " w
    [ -d "$w" ] || die "not a directory"
    GAMES=("$(basename "$(dirname "$w")")\t\t$w")
fi

bold "Found ${#GAMES[@]} unsteam game(s):"
i=1
for g in "${GAMES[@]}"; do
    IFS=$'\t' read -r appid name win64 <<<"$g"
    printf "  %d) %s\n" "$i" "$name"
    i=$((i+1))
done
echo "  a) all of them"

read -rp "Set up which? [a]: " pick
pick="${pick:-a}"

if [ "$pick" = "a" ]; then
    for g in "${GAMES[@]}"; do run_one "$g"; done
else
    idx=$((pick-1))
    [ "$idx" -ge 0 ] && [ "$idx" -lt "${#GAMES[@]}" ] || die "bad choice"
    run_one "${GAMES[$idx]}"
fi

bold "All set."
echo "Make sure Steam is running and logged in, then launch the game from your Library as normal."