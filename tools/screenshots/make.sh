#!/bin/bash
# Makes the window images in .github/screenshots, for the CurseForge page, from a character's saved data:
#   bash tools/screenshots/make.sh <WTF account dir> <realm folder> <character folder> [installed enabled]
# installed / enabled: the addon counts the game shows at the top of the window (the dump counts more folders).
# Needs LuaJIT (LUAJIT=path, else luajit), Python 3 and Microsoft Edge (EDGE=path). The window draws in the chat
# font: CHAT_FONT=path.ttf, else EllesmereUI's "EUI Highway", the font of the first images.
# dump.lua runs the addon on the saved data; page.py and render.js draw the window; Edge takes the picture.
set -e
if [ $# -lt 3 ]; then sed -n 2,6p "$0"; exit 1; fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ADDON="$(cd "$HERE/../.." && pwd)"
ADDONS="$(cd "$ADDON/.." && pwd)"
OUT="$ADDON/.github/screenshots"
LUAJIT="${LUAJIT:-luajit}"
EDGE="${EDGE:-/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe}"
CHAT_FONT="${CHAT_FONT:-$ADDONS/EllesmereUI/media/fonts/EUI Highway.ttf}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK" 2>/dev/null || true' EXIT
"$LUAJIT" "$HERE/dump.lua" "$ADDON" "$1" "$ADDONS" "$2" "$3" "$WORK/data.json" "$4" "$5"
python "$HERE/page.py" "$WORK/data.json" "$WORK/page.html" "$CHAT_FONT"
NAMES=$(python -c "import json, sys; print(' '.join(s['name'] for s in json.load(open(sys.argv[1], encoding='utf-8'))['shots']))" "$WORK/data.json")

mkdir -p "$OUT"
n=0
for name in $NAMES; do
    png="$OUT/$name.png"
    rm -f "$png"
    # each run its own profile: a lingering Edge keeps its profile locked
    "$EDGE" --headless=new --disable-gpu --no-first-run --user-data-dir="$(cygpath -w "$WORK/profile$n")" \
        --hide-scrollbars --force-device-scale-factor=1.2 --window-size=860,670 --virtual-time-budget=6000 \
        --screenshot="$(cygpath -w "$png")" "file:///$(cygpath -m "$WORK/page.html")#$n" >/dev/null 2>&1
    # Edge returns at once and writes the picture later: wait until the file stops growing
    last=-1
    for _ in $(seq 1 120); do
        sleep 0.5
        if [ -f "$png" ]; then
            size=$(stat -c %s "$png")
            if [ "$size" = "$last" ] && [ "$size" -gt 0 ]; then break; fi
            last=$size
        fi
    done
    if [ -f "$png" ]; then echo "saved $png"; else echo "FAILED $name"; fi
    n=$((n + 1))
done
