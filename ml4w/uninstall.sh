#!/bin/bash
# Goes back to the previous desktop and removes the ML4W style. The Gruvbox rice, its Quickshell
# build, your notes and the Trilium token stay.
ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/rice-ml4w"
if [ -f "$STATE/cinnamon-journal.json" ] || [ -d "$STATE/before" ]; then
    "$ROOT/bin/rice-ml4w" back || { echo "Going back reported problems - nothing was removed"; exit 1; }
fi
rm -f "$HOME/.local/bin/rice-ml4w" "$HOME/.config/autostart/cinnamon-rice-ml4w.desktop"
rm -rf "$HOME/.config/rice-ml4w" "$STATE" "${XDG_CACHE_HOME:-$HOME/.cache}/rice-ml4w"
case "$ROOT" in
    */cinnamon-rice-ml4w) rm -f "$ROOT/runtime"; rm -rf "$ROOT"; echo "Removed. The Gruvbox rice is untouched." ;;
    *) echo "Left $ROOT in place (unexpected folder name)" ;;
esac
