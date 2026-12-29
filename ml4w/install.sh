#!/bin/bash
# Installs the ML4W-style rice next to the Gruvbox rice. Run as your normal user: ./install.sh
# Nothing on the desktop changes until `rice-ml4w try` or `rice-ml4w enable`.
# No sudo, no packages, no downloads: it shares the Quickshell build of the Gruvbox rice.
set -euo pipefail
SRC="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
G="${RICE_GRUVBOX:-/home/Userscripts/cinnamon-rice}"
DEST="${RICE_ML4W_DEST:-/home/Userscripts/cinnamon-rice-ml4w}"
CONF="$HOME/.config/rice-ml4w"
say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not root"
[ -x "$G/runtime/env/bin/quickshell" ] || die "the Gruvbox rice with its Quickshell build is needed in $G"
[ "$(df --output=avail -BM "$(dirname "$DEST")" | tail -1 | tr -dc 0-9)" -gt 100 ] || die "less than 100 MB free"

# The first ML4W test version (28 Dec 2026) was mixed into the Gruvbox rice: take it out again
if [ -e "$G/bin/rice-style" ] && [ -f "$SRC/../install.sh" ]; then
    say "Putting the original Gruvbox rice back"
    /usr/bin/python3 "$G/bin/rice-style" gruvbox || true
    (cd "$SRC/.." && for d in bin cinnamon quickshell share tests docs; do
        (cd "$G" && find "$d" -type f -not -path '*/__pycache__/*' 2>/dev/null) | while read -r f; do [ -e "$f" ] || rm -f "$G/$f"; done
    done)
    find "$G/quickshell" "$G/share" -type d -empty -delete
    "$SRC/../install.sh" | sed 's/^/    /'
    /usr/bin/python3 - <<'PY'
import json, os
p = os.path.expanduser("~/.config/rice/rice.json")
try: d = json.load(open(p))
except Exception: raise SystemExit
for k in ("style", "ml4w", "gruvboxWallpaper"): d.pop(k, None)
with open(p + ".tmp", "w") as f: json.dump(d, f, indent=2, ensure_ascii=False)
os.replace(p + ".tmp", p)
PY
    rm -rf "$HOME/.local/state/rice/palette.json" "$HOME/.local/state/rice/.style.lock" "${XDG_CACHE_HOME:-$HOME/.cache}/rice"
    [ -f "$HOME/.local/state/rice/cinnamon-journal.json" ] && "$G/bin/rice" keys | sed 's/^/    /'
fi

say "Placing files in $DEST"
running=0
if [ -x "$DEST/bin/rice-ml4w" ] && "$DEST/bin/rice-ml4w" status 2>/dev/null | grep '^session: running' >/dev/null; then running=1; fi
mkdir -p "$DEST"
if [ "$SRC" != "$DEST" ]; then
    find "$DEST" -mindepth 1 -maxdepth 1 ! -name runtime -exec rm -rf {} +
    (cd "$SRC" && tar --exclude=./runtime -cf - .) | (cd "$DEST" && tar -xf -)
fi
[ -L "$DEST/runtime" ] || [ ! -e "$DEST/runtime" ] || die "$DEST/runtime is not a link"
ln -sfn "$G/runtime" "$DEST/runtime"
chmod +x "$DEST"/*.sh "$DEST"/bin/* "$DEST/cinnamon/rice-cinnamon"
icon=""
for t in Mint-Y-Aqua Mint-Y-Blue Mint-Y; do [ -d "/usr/share/icons/$t" ] && { icon=$t; break; }; done
[ -n "$icon" ] || icon=$(gsettings get org.cinnamon.desktop.interface icon-theme 2>/dev/null | tr -d "'" || true)
[ -z "$icon" ] || sed -i "s|^//@ pragma IconTheme .*|//@ pragma IconTheme $icon|" "$DEST/quickshell/shell.qml"
mkdir -p "$CONF" "$HOME/.local/bin"
ln -sfn "$DEST/bin/rice-ml4w" "$HOME/.local/bin/rice-ml4w"

# start from your Gruvbox settings (terminal, Trilium address, music folder, window rules)
if [ ! -f "$CONF/rice.json" ]; then
    if [ -f "$HOME/.config/rice/rice.json" ]; then cp "$HOME/.config/rice/rice.json" "$CONF/rice.json"
    else echo '{ "terminal": "x-terminal-emulator", "fileManager": "nemo", "clock24h": true }' >"$CONF/rice.json"; fi
fi
if [ ! -f "$CONF/wm.json" ]; then
    if [ -f "$HOME/.config/rice/wm.json" ]; then cp "$HOME/.config/rice/wm.json" "$CONF/wm.json"; else cp "$DEST/share/wm.json.example" "$CONF/wm.json"; fi
fi
if [ $running = 1 ]; then
    say "Restarting it with the new files"
    "$DEST/bin/rice-ml4w" keys >/dev/null; "$DEST/bin/rice-ml4w" restart
else
    say "Installed. Your desktop has not changed. Next: rice-ml4w try"
fi
