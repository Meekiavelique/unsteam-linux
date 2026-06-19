set -euo pipefail

WIN64="" ; PREFIX="" ; APPID="" ; FAKE_APPID=""
STEAM_ROOT="${STEAM_ROOT:-$HOME/.local/share/Steam}"
while [ $# -gt 0 ]; do
  case "$1" in
    --win64)  WIN64="$2"; shift 2;;
    --prefix) PREFIX="$2"; shift 2;;
    --appid)  APPID="$2"; shift 2;;
    --fake-appid) FAKE_APPID="$2"; shift 2;;
    *) echo "unknown arg: $1"; exit 1;;
  esac
done
die(){ echo "ERROR: $*" >&2; exit 1; }

command -v x86_64-w64-mingw32-gcc >/dev/null || die "mingw-w64 not installed"
[ -n "$WIN64" ] && [ -d "$WIN64" ] || die "--win64 dir missing"
[ -f "$WIN64/unsteam_loader64.exe" ] || die "unsteam_loader64.exe not found in $WIN64"
if [ -z "$PREFIX" ]; then [ -n "$APPID" ] || die "need --prefix or --appid"
  PREFIX="$STEAM_ROOT/steamapps/compatdata/$APPID/pfx"; fi
[ -d "$PREFIX" ] || die "prefix not found: $PREFIX (launch the game via Steam once first)"

if [ -z "$FAKE_APPID" ]; then
  FAKE_APPID="$(grep -iE '^fake_app_id' "$WIN64/unsteam.ini" 2>/dev/null | head -1 | cut -d= -f2 | tr -d ' \r')"
  [ -n "$FAKE_APPID" ] || FAKE_APPID=480
fi
HERE="$(cd "$(dirname "$0")" && pwd)"

x86_64-w64-mingw32-gcc -O2 -mwindows "$HERE/src/steam_stub.c"       -o "$WIN64/steam.exe"
x86_64-w64-mingw32-gcc -O2 -mwindows "$HERE/src/unsteam_launcher.c" -o "$WIN64/unsteam_launcher.exe"

if [ ! -f "$WIN64/unsteam_loader64_real.exe" ]; then
  cp "$WIN64/unsteam_loader64.exe" "$WIN64/unsteam_loader64_real.exe"
fi
cp "$WIN64/unsteam_launcher.exe" "$WIN64/unsteam_loader64.exe"

[ -f "$WIN64/steam_appid.txt" ] && [ ! -f "$WIN64/steam_appid.txt.orig" ] && cp "$WIN64/steam_appid.txt" "$WIN64/steam_appid.txt.orig"
printf '%s' "$FAKE_APPID" > "$WIN64/steam_appid.txt"

LS64="$PREFIX/drive_c/windows/system32/lsteamclient.dll"
LS32="$PREFIX/drive_c/windows/syswow64/lsteamclient.dll"
[ -f "$LS64" ] || die "lsteamclient.dll missing in prefix (need Proton, not vanilla Wine)"
SDIR="$PREFIX/drive_c/Program Files (x86)/Steam"; mkdir -p "$SDIR"
for pair in "steamclient64.dll:$LS64" "steamclient.dll:$LS32"; do
  name="${pair%%:*}"; src="${pair##*:}"; [ -f "$src" ] || continue
  [ -f "$SDIR/$name" ] && [ ! -f "$SDIR/$name.orig" ] && cp "$SDIR/$name" "$SDIR/$name.orig"
  cp "$src" "$SDIR/$name"
done
echo "   ✓ installed (appid $FAKE_APPID) — launch from Steam as usual"
