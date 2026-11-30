#!/bin/bash
# Refresh the README screenshots from the running rice. Personal content (notes, what is playing,
# window titles, typed queries) is blurred by `rice screenshot`.
#
#   docs/make-screenshots.sh [OUT_DIR] [SHOT...]   default: this docs/ folder, all shots
#   shots: desktop dashboard launcher keys tiling
#
# Takes over the screen for about half a minute: switches to an empty workspace, opens the
# dashboard, launcher and key list, starts three demo terminals, then puts everything back.
set -uo pipefail

HERE=$(dirname "$(readlink -f "$0")")
REPO=$(dirname "$HERE")
OUT=$(realpath -m "${1:-$HERE}")
[ $# -gt 0 ] && shift
ALL="desktop dashboard launcher keys tiling"
shots=("$@"); [ ${#shots[@]} -gt 0 ] || read -ra shots <<<"$ALL"
for s in "${shots[@]}"; do
    [[ " $ALL " == *" $s "* ]] || { echo "unknown shot: $s (choose from: $ALL)"; exit 1; }
done
want() { [[ " ${shots[*]} " == *" $1 "* ]]; }
RICE_ROOT=${RICE_ROOT:-/home/Userscripts/cinnamon-rice}
B="$RICE_ROOT/bin"
P=/usr/bin/python3

ipc() { "$B/rice-ipc" "$@" >/dev/null 2>&1; }
wm() { "$P" "$B/rice-wm" "$@"; }
jget() { "$P" -c 'import json, sys; s = json.load(sys.stdin); exec(sys.argv[1])' "$1"; }

[ -x "$B/rice-shot" ] || { echo "rice-shot not found in $B - update the rice first (./install.sh)"; exit 1; }
"$B/rice-ipc" privacy rects >/dev/null 2>&1 || { echo "the rice is not running (rice start)"; exit 1; }
"$P" -c 'import PIL' 2>/dev/null || { echo "needs python3-pil:  sudo apt install python3-pil"; exit 1; }
want tiling && ! command -v alacritty >/dev/null && { echo "needs alacritty for the tiling screenshot"; exit 1; }

state=$(wm state) || { echo "the tiler is not answering (rice status)"; exit 1; }
orig=$(jget 'print(s["desktop"] + 1)' <<<"$state")
free=$(jget 'occ = set(s["occupied"]); f = [i for i in range(s["desktops"]) if i not in occ]; print(f[-1] + 1 if f else "")' <<<"$state")
[ -n "$free" ] || { echo "no empty workspace to work on - close a few windows first"; exit 1; }

# windows on the current workspace that are not ours (sticky ones included) - must be none
foreign() {
    "$P" - "$@" <<'PY'
import sys
from Xlib import X, display
d = display.Display()
r = d.screen().root
A = d.intern_atom
def prop(w, name, typ=X.AnyPropertyType):
    try:
        p = w.get_full_property(A(name), typ)
        return p.value if p else None
    except Exception:
        return None
cur = (prop(r, "_NET_CURRENT_DESKTOP") or [0])[0]
allowed = set(sys.argv[1:])
normal = {A("_NET_WM_WINDOW_TYPE_NORMAL"), A("_NET_WM_WINDOW_TYPE_DIALOG")}
hidden = A("_NET_WM_STATE_HIDDEN")
for wid in prop(r, "_NET_CLIENT_LIST") or []:
    w = d.create_resource_object("window", wid)
    desk = prop(w, "_NET_WM_DESKTOP")
    if desk is None or len(desk) == 0 or desk[0] not in (cur, 0xFFFFFFFF):
        continue
    types = list(prop(w, "_NET_WM_WINDOW_TYPE") or [])
    if types and types[0] not in normal:
        continue        # first type is the real one (Qt docks also list NORMAL as fallback)
    if hidden in set(prop(w, "_NET_WM_STATE") or []):
        continue
    name = prop(w, "_NET_WM_NAME", A("UTF8_STRING")) or prop(w, "WM_NAME") or b""
    name = name.decode("utf-8", "replace") if isinstance(name, bytes) else str(name)
    if name not in allowed:
        print(name or hex(wid))
PY
}
check() {
    local bad
    bad=$(foreign "$@")
    if [ -n "$bad" ]; then
        echo "  stopped: other windows are showing on workspace $free: $(echo "$bad" | head -3 | paste -sd ',' -)"
        echo "  nothing was kept from this run - move or close them and run it again"
        rm -f "$OUT"/*.png.new
        exit 1
    fi
}
# take NAME [allowed window titles...]: checked right before and right after the capture
take() {
    local name=$1; shift
    check "$@"
    echo "  $name"
    "$P" "$B/rice-shot" "$OUT/$name.png.new" >/dev/null || { echo "  screenshot failed"; exit 1; }
    check "$@"
}

pids=()
done_ok=0
cleanup() {
    ipc overlay close
    ipc overlay quiet false
    [ ${#pids[@]} -gt 0 ] && kill "${pids[@]}" 2>/dev/null
    ipc desktop on
    wm workspace "$orig" >/dev/null
    if [ $done_ok = 1 ]; then
        for f in "${shots[@]}"; do mv -f "$OUT/$f.png.new" "$OUT/$f.png"; done
    else
        rm -f "$OUT"/*.png.new
    fi
}
trap cleanup EXIT
trap 'exit 1' INT TERM

mkdir -p "$OUT"
# a freshly (re)started shell needs a moment to load the app list for the launcher
qp=$(pgrep -u "$UID" -f "quickshell.* -c rice" | head -1)
up=$(ps -o etimes= -p "${qp:-1}" 2>/dev/null | tr -d ' ')
[ -n "$up" ] && [ "$up" -lt 10 ] && sleep $((10 - up))

echo "Taking screenshots on workspace $free (don't touch the laptop for ~45 s):"
ipc overlay close
ipc overlay quiet true            # overlays won't move focus (that can pull windows over)
ipc desktop on
wm workspace "$free" >/dev/null
sleep 2
want desktop && take desktop

# overlays: hide the desktop widgets underneath first, so only what is on top gets measured
ipc desktop off
want dashboard && { ipc dashboard toggle; sleep 2.5; take dashboard; ipc overlay close; sleep 1; }
want launcher && { ipc launcher search "fi"; sleep 2; take launcher; ipc overlay close; sleep 1; }
want keys && { ipc keys toggle; sleep 2; take keys; ipc overlay close; sleep 1; }

# tiling: three terminals with public content only (no prompt, no user or host name, no editor)
palette='for c in 282828 cc241d 98971a d79921 458588 b16286 689d6a a89984 928374 fb4934 b8bb26 fabd2f 83a598 d3869b 8ec07c ebdbb2; do printf "  \e[48;2;%d;%d;%dm          \e[0m  #%s\n" 0x${c:0:2} 0x${c:2:2} 0x${c:4:2} $c; done; exec sleep 600'
listing='cd "$1" && printf "\e[1mcinnamon-rice\e[0m\n\n" && ls --color=always -p . bin quickshell; exec sleep 600'
if want tiling; then
alacritty --title "keys" -e bash -c '"$0" "$1"; exec sleep 600' /usr/bin/python3 "$HERE/demo-keys.py" >/dev/null 2>&1 & pids+=($!)
sleep 1.5
alacritty --title "gruvbox palette" -e bash -c "$palette" >/dev/null 2>&1 & pids+=($!)
sleep 1.5
alacritty --title "files" -e bash -c "$listing" _ "$REPO" >/dev/null 2>&1 & pids+=($!)
sleep 6
take tiling "keys" "gruvbox palette" "files"
fi
done_ok=1
echo "Saved to $OUT: $(echo "${shots[*]}" | sed 's/ /, /g') (.png)"
