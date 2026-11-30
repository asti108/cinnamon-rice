#!/bin/bash
# Refresh the README screenshots from the running rice. Personal content (notes, what is playing,
# window titles, typed queries) is blurred by `rice screenshot`.
#
#   docs/make-screenshots.sh [OUT_DIR]        default: this docs/ folder
#
# Takes over the screen for about half a minute: switches to an empty workspace, opens the
# dashboard, launcher and key list, starts three demo terminals, then puts everything back.
set -uo pipefail

HERE=$(dirname "$(readlink -f "$0")")
REPO=$(dirname "$HERE")
OUT=$(realpath -m "${1:-$HERE}")
RICE_ROOT=${RICE_ROOT:-/home/Userscripts/cinnamon-rice}
B="$RICE_ROOT/bin"
P=/usr/bin/python3

ipc() { "$B/rice-ipc" "$@" >/dev/null 2>&1; }
wm() { "$P" "$B/rice-wm" "$@"; }
shot() { echo "  $1"; "$P" "$B/rice-shot" "$OUT/$1.png" >/dev/null || { echo "  screenshot failed"; exit 1; }; }
jget() { "$P" -c 'import json, sys; s = json.load(sys.stdin); exec(sys.argv[1])' "$1"; }

[ -x "$B/rice-shot" ] || { echo "rice-shot not found in $B - update the rice first (./install.sh)"; exit 1; }
"$B/rice-ipc" privacy rects >/dev/null 2>&1 || { echo "the rice is not running (rice start)"; exit 1; }
"$P" -c 'import PIL' 2>/dev/null || { echo "needs python3-pil:  sudo apt install python3-pil"; exit 1; }
command -v alacritty >/dev/null || { echo "needs alacritty for the tiling screenshot"; exit 1; }

state=$(wm state) || { echo "the tiler is not answering (rice status)"; exit 1; }
orig=$(jget 'print(s["desktop"] + 1)' <<<"$state")
free=$(jget 'occ = set(s["occupied"]); f = [i for i in range(s["desktops"]) if i not in occ]; print(f[-1] + 1 if f else "")' <<<"$state")
[ -n "$free" ] || { echo "no empty workspace to work on - close a few windows first"; exit 1; }

pids=()
cleanup() {
    ipc overlay close
    [ ${#pids[@]} -gt 0 ] && kill "${pids[@]}" 2>/dev/null
    ipc desktop on
    wm workspace "$orig" >/dev/null
}
trap cleanup EXIT
trap 'exit 1' INT TERM

mkdir -p "$OUT"
echo "Taking screenshots on workspace $free (don't touch the laptop for ~40 s):"
ipc overlay close
ipc desktop on
wm workspace "$free" >/dev/null
sleep 2
shot desktop

# overlays: hide the desktop widgets underneath first, so only what is on top gets measured
ipc desktop off
ipc dashboard toggle; sleep 2.5; shot dashboard; ipc overlay close; sleep 1
ipc launcher search "fi"; sleep 2; shot launcher; ipc overlay close; sleep 1
ipc keys toggle; sleep 2; shot keys; ipc overlay close; sleep 1

# tiling: three terminals with public content only (no prompt, no user or host name)
palette='for c in 282828 cc241d 98971a d79921 458588 b16286 689d6a a89984 928374 fb4934 b8bb26 fabd2f 83a598 d3869b 8ec07c ebdbb2; do printf "  \e[48;2;%d;%d;%dm          \e[0m  #%s\n" 0x${c:0:2} 0x${c:2:2} 0x${c:4:2} $c; done; exec sleep 600'
listing='cd "$1" && printf "\e[1mcinnamon-rice\e[0m\n\n" && ls --color=always -p . bin quickshell; exec sleep 600'
alacritty --title "nvim  shell.qml" -e nvim -R "$REPO/quickshell/shell.qml" >/dev/null 2>&1 & pids+=($!)
sleep 1.5
alacritty --title "gruvbox palette" -e bash -c "$palette" >/dev/null 2>&1 & pids+=($!)
sleep 1.5
alacritty --title "files" -e bash -c "$listing" _ "$REPO" >/dev/null 2>&1 & pids+=($!)
sleep 6
shot tiling

echo "Saved to $OUT: desktop, dashboard, launcher, keys, tiling (.png)"
