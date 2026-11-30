#!/usr/bin/python3
"""Keybindings as a coloured list, for the tiling screenshot (docs/make-screenshots.sh)."""
import json
import os
import re
import shutil

HERE = os.path.dirname(os.path.realpath(__file__))
data = json.load(open(os.path.join(HERE, "..", "cinnamon", "keybinds.json")))

Y, A, F, G, B, R = "\033[1;33m", "\033[36m", "\033[37m", "\033[90m", "\033[1m", "\033[0m"


def pretty(k):
    k = k.replace("<Super>", "Super+").replace("<Shift>", "Shift+").replace("<Control>", "Ctrl+").replace("<Alt>", "Alt+")
    k = re.sub(r"\+space$", "+Space", k)
    k = re.sub(r"\+([a-z])$", lambda m: "+" + m.group(1).upper(), k)
    return k.replace("+period", "+.").replace("+comma", "+,").replace("+slash", "+/").replace("+minus", "+-").replace("+equal", "+=")


rows, cols = shutil.get_terminal_size((100, 45))
out = [f"{B}cinnamon-rice{R}  {G}keys (Super+/ shows them on screen){R}", ""]
group = None
for b in data["bindings"]:
    if b.get("hidden"):
        continue
    if b["group"] != group:
        group = b["group"]
        out += ["", f"{Y}{group}{R}"] if out[-1] != "" else [f"{Y}{group}{R}"]
    keys = " / ".join(pretty(k) for k in b["keys"])
    out.append(f"  {A}{keys:<30}{R} {F}{b['desc']}{R}")
print("\n".join(out[: rows - 1]))
