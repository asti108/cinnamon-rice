#!/bin/bash
# Removes cinnamon-rice and puts Cinnamon back exactly as it was before `rice enable`.
#   ./uninstall.sh           everything (unsynced notes are exported to your home folder first)
#   ./uninstall.sh --keep    revert the desktop but keep the files (re-enable later with: rice enable)
set -uo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/rice"
CONF="$HOME/.config/rice"
KEEP=0
[ "${1:-}" = "--keep" ] && KEEP=1

echo "==> stopping the rice"
"$ROOT/bin/rice" stop >/dev/null 2>&1
systemctl --user stop cinnamon-rice-build.service 2>/dev/null
pkill -u "$UID" -f "install.sh --stage-build" 2>/dev/null
rm -f "$HOME/.config/autostart/cinnamon-rice.desktop"

echo "==> restoring Cinnamon settings"
if [ -f "$STATE/cinnamon-journal.json" ]; then
    /usr/bin/python3 "$ROOT/cinnamon/rice-cinnamon" restore || { echo "Restore reported problems - files kept so you can retry: $ROOT/uninstall.sh"; exit 1; }
else
    echo "    nothing was changed"
fi

if [ $KEEP = 1 ]; then
    echo "Desktop reverted. Files kept in $ROOT (rice enable switches back)."
    exit 0
fi

echo "==> saving notes that never reached Trilium"
if [ -f "$STATE/notes.json" ]; then
    out="$HOME/rice-unsynced-notes-$(date +%F-%H%M).md"
    /usr/bin/python3 - "$STATE/notes.json" "$out" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
dirty = [x for x in d.get("drafts", {}).values() if x.get("dirty") and (x.get("text", "").strip() or x.get("title", "").strip())]
if dirty:
    with open(sys.argv[2], "w") as f:
        for x in dirty:
            f.write("# " + (x.get("title") or "Untitled") + "\n\n" + x.get("text", "") + "\n\n---\n\n")
    print(f"    {len(dirty)} unsynced note(s) saved to {sys.argv[2]}")
else:
    print("    none - everything is in Trilium")
PY
fi

echo "==> removing files"
rm -f "$HOME/.config/quickshell/rice" "$HOME/.local/bin/rice"
rmdir "$HOME/.config/quickshell" 2>/dev/null
if [ -s "$CONF/trilium.token" ]; then
    shred -u "$CONF/trilium.token" 2>/dev/null || rm -f "$CONF/trilium.token"
    echo "    deleted the Trilium token file - also delete the token in Trilium (Options -> ETAPI)"
fi
rm -rf "$CONF" "$STATE"
if [ -f "$HOME/.local/share/fonts/JetBrainsMonoNerd/.installed-by-cinnamon-rice" ]; then
    echo "    kept JetBrainsMono Nerd Font (~/.local/share/fonts/JetBrainsMonoNerd) - your terminal may use it"
fi
case "$ROOT" in
    */cinnamon-rice) rm -rf "$ROOT" && echo "    removed $ROOT" ;;
    *) echo "    left $ROOT in place (unexpected folder name)" ;;
esac
echo "Done. Log out and back in if anything still looks riced."
