#!/usr/bin/python3
"""rice-ml4w selftest - presses through every part of the running ML4W desktop and reports what fails.

Uses its own test windows on the last workspace. Never locks, logs out or shuts down, never writes notes,
prints no window titles, file names, notes or addresses. Every setting it changes is put back.
Hands off mouse and keyboard while it runs (about 2 minutes); Ctrl+C stops it and still restores."""
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import wave

ROOT = os.path.realpath(os.path.join(os.path.dirname(os.path.realpath(__file__)), ".."))
BIN = os.path.join(ROOT, "bin")
CONF = os.path.expanduser("~/.config/rice-ml4w/rice.json")
STATE = os.path.expanduser("~/.local/state/rice-ml4w")
res, procs, opened = [], [], []


def sh(*a, t=8, env=None):
    try:
        return subprocess.run(a, capture_output=True, text=True, timeout=t, env=env).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def ipc(*a): return sh(BIN + "/rice-ipc", *a)
def wm(*a): return sh("/usr/bin/python3", BIN + "/rice-wm", *a)
def theme(*a): return sh("/usr/bin/python3", BIN + "/rice-style", *a, t=90 if a[0] == "list" else 15)
def key(*k): sh("xdotool", "key", "--clearmodifiers", *k)
def gs(*a): return sh("gsettings", "get", *a).strip("'")


def state():
    try:
        return json.loads(wm("state"))
    except ValueError:
        return {}


def jipc(*a):
    try:
        return json.loads(ipc(*a))
    except ValueError:
        return {}


def wait(f, t=3.0):
    end = time.time() + t
    while True:
        v = f()
        if v or time.time() > end:
            return v
        time.sleep(0.12)


def check(group, name, ok, detail=""):
    res.append((group, name, bool(ok), detail))
    print(f"  {'ok  ' if ok else 'FAIL'}  {name}" + (f"  ({detail})" if detail and not ok else ""), flush=True)
    return bool(ok)


def note(name): print(f"  --    {name}", flush=True)
def head(t): print(f"== {t}", flush=True)


def click(x, y, b=1):
    sh("xdotool", "mousemove", str(x), str(y)); time.sleep(0.25)
    sh("xdotool", "click", str(b))


def geo(w):
    g = dict(re.findall(r"(\w+)=(-?\d+)", sh("xdotool", "getwindowgeometry", "--shell", str(w))))
    return tuple(int(g.get(k, 0)) for k in ("X", "Y", "WIDTH", "HEIGHT"))


def ids(): return {a["id"] for a in state().get("apps", [])}
def current(): return ipc("overlay", "current")


def close_new(before):
    for w in ids() - before:
        wm("close-id", str(w))


def test_window(n):
    p = subprocess.Popen(["/usr/bin/python3", ROOT + "/tests/window.py", f"rice-selftest-{n}"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    procs.append(p)


# ---------------------------------------------------------------- the tests
def t_base():
    head("processes")
    check("base", "bar, dock and widgets answer", ipc("overlay", "quiet", "false") == "" and current() == "")
    check("base", "tiler answers", state().get("desktops"))
    check("base", "10 workspaces", state().get("desktops") == 10, str(state().get("desktops")))
    a = state().get("workarea") or [0, 0, 0, 0]
    check("base", "bar keeps its space at the top", a[1] >= 38, f"work area {a}")
    check("base", "colours exist", os.path.isfile(STATE + "/palette.json"))
    check("base", "notifications work", "Cinnamon" in sh("gdbus", "call", "--session", "--dest", "org.freedesktop.Notifications", "--object-path", "/org/freedesktop/Notifications", "--method", "org.freedesktop.Notifications.GetServerInformation", "--timeout", "3").title() or "cinnamon" in sh("ps", "-eo", "comm"))


def t_overlays():
    head("panels: shortcut opens it, it has the keyboard, Esc closes it")
    for name, k in (("launcher", "super+space"), ("dashboard", "super+a"), ("keys", "super+slash"), ("power", "super+ctrl+p"),
                    ("carousel", "super+w"), ("wallpaper", "super+ctrl+w"), ("calendar", "super+ctrl+c"), ("settings", "super+s")):
        key(k)
        op = wait(lambda: current() == name, 2.5)
        foc = op and wait(lambda: sh("xdotool", "getwindowfocus", "getwindowname") == "rice-" + name, 2.5)
        key("Escape") if foc else ipc("overlay", "close")
        cl = wait(lambda: current() == "", 2)
        check("panels", f"{name} ({k})", op and foc and cl, "does not open" if not op else "no keyboard focus" if not foc else "Esc does not close it")
        ipc("overlay", "close")
        time.sleep(0.3)


def t_launch():
    head("starting apps")
    info = jipc("dockinfo", "list")
    fm = info.get("files")
    check("apps", "file manager is known to the dock", fm, "no .desktop entry matches fileManager in rice.json")
    wm("workspace", "10"); time.sleep(0.6)
    before = ids()
    t0 = time.time()
    exe = "nemo" if sh("which", "nemo") else None
    if exe:
        clean = {k: v for k, v in os.environ.items()}
        with tempfile.TemporaryFile("w+") as err:
            p = subprocess.Popen([exe], stdout=subprocess.DEVNULL, stderr=err, cwd=os.path.expanduser("~"), env=clean)
            ok = wait(lambda: ids() - before, 40)
            check("apps", "nemo started directly", ok, f"no window after 40 s, exit code {p.poll()}, messages: {err.seek(0) or ''}" + re.sub(r"/home/\S+|file://\S+", "<path>", err.read()[-600:]).replace("\n", " | "))
            if ok:
                note(f"nemo needs {time.time() - t0:.1f} s for its window")
        close_new(before); wait(lambda: not ids() - before, 4)
    for way in ("dock click", "launcher F1", "launcher Enter"):
        before = ids()
        if way == "dock click":
            info = jipc("dockinfo", "list")
            ic = next((i for i in info.get("icons", []) if i["key"] == fm), None)
            if not ic:
                note("Files is not in the dock"); continue
            if ic["windows"]:
                note("Files is already open somewhere: a dock click goes to that window instead"); continue
            always = theme("status").endswith("dock: always") or "dock: always" in theme("status")
            if not always:
                theme("dock", "always"); time.sleep(1); ic = next(i for i in jipc("dockinfo", "list")["icons"] if i["key"] == fm)
            click(ic["x"], ic["y"])
        else:
            ipc("launcher", "search", "files"); wait(lambda: sh("xdotool", "getwindowfocus", "getwindowname") == "rice-launcher", 2)
            time.sleep(0.4)
            first = jipc("launcherinfo", "first")
            if first.get("id") != fm:
                ipc("overlay", "close"); ipc("launcher", "search", "nemo" if "nemo" in (fm or "") else (fm or "files")); time.sleep(0.8); first = jipc("launcherinfo", "first")
                note(f"searching 'files' lists '{first.get('id') or first.get('kind')}' first")
            key("F1" if way.endswith("F1") else "Return")
        t0 = time.time(); ok = wait(lambda: ids() - before, 40); took = time.time() - t0
        w = next((a for a in state().get("apps", []) if a["id"] in ids() - before), None)
        check("apps", f"Files opens: {way}", ok, "no new window after 40 s")
        if ok and took > 3:
            check("apps", f"  quickly: {way}", False, f"took {took:.0f} s, see: rice-ml4w filecheck")
        if w:
            check("apps", f"  on this workspace: {way}", w["desktop"] == state().get("desktop"), f"opened on workspace {w['desktop'] + 1}")
        ipc("overlay", "close"); close_new(before); wait(lambda: not ids() - before, 4); time.sleep(0.4)
    before = ids()
    key("super+e")
    check("apps", "Files opens: Super+E", wait(lambda: ids() - before, 40), "no new window after 40 s")
    close_new(before); wait(lambda: not ids() - before, 4)
    before = ids()
    key("super+Return")
    check("apps", "terminal opens: Super+Enter", wait(lambda: ids() - before, 8), "no new window after 8 s")
    close_new(before); wait(lambda: not ids() - before, 4)
    ipc("launcher", "search", "=12*12"); time.sleep(0.5)
    check("apps", "launcher calculates", jipc("launcherinfo", "first").get("kind") == "calc")
    ipc("overlay", "close")


def t_dock():
    head("dock")
    theme("dock", "always"); time.sleep(1.2)
    a = state().get("workarea") or [0, 0, 0, 0]
    info = jipc("dockinfo", "list")
    check("dock", "always: visible and keeps its space", info.get("visible") and a[1] + a[3] <= SH - 55, f"work area {a}")
    test_window(9)
    w = wait(lambda: next((x for x in state().get("apps", []) if "selftest" in (x["class"] + x["instance"]).lower()), None), 6)
    ic = w and wait(lambda: next((i for i in jipc("dockinfo", "list").get("icons", []) if "selftest" in i["key"]), None), 3)
    if check("dock", "a new window gets an icon", ic):
        time.sleep(0.4)
        ic = next(i for i in jipc("dockinfo", "list")["icons"] if "selftest" in i["key"])
        click(ic["x"], ic["y"], 3)
        op = wait(lambda: current() == "dockmenu", 2)
        check("dock", "right click opens the menu and closes nothing", op and w["id"] in ids(), f"menu '{current()}', window there: {w['id'] in ids()}")
        key("Escape"); check("dock", "Esc closes the menu", wait(lambda: current() == "", 2)); ipc("overlay", "close")
        wm("workspace", "9"); time.sleep(0.6)
        click(ic["x"], ic["y"])
        check("dock", "click goes to the window on its workspace", wait(lambda: state().get("activeId") == w["id"], 3), f"workspace {state().get('desktop', -1) + 1}")
        wm("workspace", "10"); time.sleep(0.5)
        wm("close-id", str(w["id"]))
        check("dock", "closing works", wait(lambda: w["id"] not in ids(), 3))
    theme("dock", "off"); time.sleep(0.9)
    check("dock", "off: hidden", not jipc("dockinfo", "list").get("visible"))
    theme("dock", "auto"); time.sleep(0.9)
    a = state().get("workarea") or [0, 0, 0, 0]
    check("dock", "auto: takes no space", a[1] + a[3] >= SH - 5 or PANEL, f"work area {a}")


def t_tiling():
    head("tiling")
    wm("workspace", "10"); time.sleep(0.5)
    if state().get("windows"):
        note("workspace 10 has windows of yours: tiling is tested on 9"); wm("workspace", "9"); time.sleep(0.5)
        if state().get("windows"):
            note("workspace 9 too: skipped"); return
    base = state().get("desktop")
    lay, paused = state().get("layout"), state().get("paused")
    if paused:
        wm("pause"); time.sleep(0.4)
    wm("layout", "tall")
    w = []
    for n in (1, 2, 3):
        old = ids(); test_window(n)
        new = wait(lambda: ids() - old, 6)
        w += list(new or [])
        time.sleep(0.5)
    if not check("tiling", "three test windows", len(w) == 3):
        return
    time.sleep(0.8)
    g = [geo(x) for x in w]
    def overlap(a, b): return min(a[0] + a[2], b[0] + b[2]) - max(a[0], b[0]) > 12 and min(a[1] + a[3], b[1] + b[3]) - max(a[1], b[1]) > 45
    check("tiling", "tall: windows side by side, none overlap", not any(overlap(g[i], g[j]) for i in range(3) for j in range(i)), str(g))
    check("tiling", "windows stay below the bar", min(x[1] for x in g) >= 40, str(g))
    m = max(w, key=lambda x: geo(x)[3]); a = geo(m)[2]
    key("super+shift+Right"); time.sleep(0.8)
    check("tiling", "Super+Shift+Right resizes", abs(geo(m)[2] - a) > 20, f"{a} -> {geo(m)[2]}")
    key("super+shift+Left"); time.sleep(0.5)
    wm("activate-id", str(m)); time.sleep(0.4)
    side = "Right" if geo(m)[0] < SW / 3 else "Left"
    key("super+" + side)
    check("tiling", "Super+arrow moves the focus", wait(lambda: state().get("activeId") not in (m, 0), 2))
    wm("activate-id", str(m)); time.sleep(0.4); a = geo(m)
    key("super+alt+" + side); time.sleep(0.8)
    check("tiling", "Super+Alt+arrow moves the window", geo(m) != a)
    key("super+g"); time.sleep(0.7); check("tiling", "Super+G: next layout", state().get("layout") != "tall", str(state().get("layout")))
    wm("layout", "monocle"); time.sleep(0.8); check("tiling", "monocle: full size", all(geo(x)[2] > SW * 0.9 for x in w), str([geo(x) for x in w]))
    wm("layout", "tall"); time.sleep(0.6)
    # windows one on another must become tiled with one press of the layout button
    apart = lambda: len({geo(x)[:2] for x in w}) == 3
    wm("layout", "monocle"); time.sleep(0.8); wm("tile"); time.sleep(1); check("tiling", "tiling button: stacked windows side by side", apart(), str([geo(x) for x in w]))
    key("super+m"); time.sleep(0.8); wm("tile"); time.sleep(1.2); check("tiling", "tiling button: maximized window joins", apart() and all(geo(x)[2] < SW - 20 for x in w), str([geo(x) for x in w]))
    wm("pause"); time.sleep(0.5); wm("tile"); time.sleep(1); check("tiling", "tiling button: works while paused", not state().get("paused"))
    wm("layout", "tall"); time.sleep(0.6)
    act = state().get("activeId")
    key("super+t"); time.sleep(0.7); check("tiling", "Super+T: floats", state().get("windows") == 2, str(state().get("windows")))
    key("super+t"); time.sleep(0.7); check("tiling", "Super+T: tiles again", state().get("windows") == 3, str(state().get("windows")))
    for k, n in (("super+m", "Super+M: maximize"), ("super+f", "Super+F: fullscreen")):
        key(k); ok = wait(lambda: geo(act)[2] >= SW - 20, 2); key(k); time.sleep(0.8)
        check("tiling", n + " and back", ok and geo(act)[2] < SW - 20, str(geo(act)))
    other = 8 if base == 9 else 9
    wm("movetoworkspace", str(other)); time.sleep(0.8)
    d = {x["id"]: x["desktop"] for x in state().get("apps", [])}
    check("tiling", "window goes to another workspace", d.get(act) == other - 1, str(d.get(act)))
    wm("workspace", "3"); time.sleep(0.6); check("tiling", "workspace switching", state().get("desktop") == 2)
    key(f"super+{(base + 1) % 10}"); check("tiling", "Super+number", wait(lambda: state().get("desktop") == base, 2))
    x = next(i for i in w if i != act); wm("activate-id", str(x)); time.sleep(0.4)
    key("super+q"); check("tiling", "Super+Q closes the window", wait(lambda: x not in ids(), 3))
    for i in w:
        wm("close-id", str(i))
    wm("layout", lay or "tall")
    if paused:
        wm("pause")


def t_look():
    head("look")
    def pal():
        with open(STATE + "/palette.json") as f:
            return json.load(f)
    p = pal(); m = p["mode"]
    gtk = gs("org.cinnamon.desktop.interface", "gtk-theme")
    key("super+shift+m"); check("look", "Super+Shift+M: dark / light", wait(lambda: pal()["mode"] != m, 4))
    time.sleep(0.8); check("look", "window theme follows", gs("org.cinnamon.desktop.interface", "gtk-theme") != gtk or not os.path.isdir("/usr/share/themes/Mint-Y-Dark"), gtk)
    theme("toggle")
    for n, hue in (("teal-streaks", None), ("amber-dunes", None)):
        old = pal()["hue"]; theme("wallpaper", f"{ROOT}/share/wallpapers/{n}.jpg"); time.sleep(0.4)
        if old == pal()["hue"] and conf0.get("ml4w", {}).get("fromWallpaper", True):
            check("look", "colours follow the wallpaper", False, n); break
    else:
        check("look", "colours follow the wallpaper", True)
    check("look", "wallpaper reaches Cinnamon", "amber-dunes" in gs("org.cinnamon.desktop.background", "picture-uri"))
    for mode, y in (("pill", 48), ("fullwidth", 40), ("expanded", 48)):
        theme("bar", mode)
        check("look", f"bar: {mode}", wait(lambda: (state().get("workarea") or [0, 0])[1] == y, 3), str(state().get("workarea")))
    ipc("bar", "toggle"); check("look", "bar can be hidden", wait(lambda: (state().get("workarea") or [0, 99])[1] < 40, 3)); ipc("bar", "toggle"); time.sleep(0.6)
    n = len([l for l in theme("list").splitlines() if l.startswith("{")])
    check("look", f"wallpaper list ({n})", n > 3)


def t_sound():
    head("sound, screen, power, network")
    env = dict(os.environ, LC_ALL="C")
    def vol(what="sink"):
        m = re.search(r"(\d+)%", sh("pactl", f"get-{what}-volume", f"@DEFAULT_{what.upper()}@", env=env)); return int(m[1]) if m else None
    v = vol()
    if v is None:
        check("system", "sound output", False, "pactl finds none")
    else:
        muted = "yes" in sh("pactl", "get-sink-mute", "@DEFAULT_SINK@", env=env)
        n = 30 if v != 30 else 35
        sh("pactl", "set-sink-volume", "@DEFAULT_SINK@", f"{n}%")
        check("system", "bar notices volume changes", wait(lambda: ipc("info", "volume") == str(n), 3), f"bar shows {ipc('info', 'volume')}, real {n}")
        sh("pactl", "set-sink-volume", "@DEFAULT_SINK@", f"{v}%"); sh("pactl", "set-sink-mute", "@DEFAULT_SINK@", "1" if muted else "0")
    ipc("settings", "toggle"); time.sleep(1.5); i = jipc("info", "hardware"); ipc("overlay", "close")
    names = len([l for l in sh("pactl", "list", "short", "sinks", env=env).splitlines() if l])
    check("system", f"sidebar lists the sound outputs ({names})", i.get("sinks") == names, str(i.get("sinks")))
    b = i.get("brightness", -1)
    if b < 0:
        note("screen brightness: not adjustable here, slider hidden")
    else:
        base = ["gdbus", "call", "--session", "--timeout", "3", "--dest", "org.cinnamon.SettingsDaemon.Power", "--object-path", "/org/cinnamon/SettingsDaemon/Power", "--method", "org.cinnamon.SettingsDaemon.Power.Screen."]
        rd = lambda: int((re.search(r"(\d+),?\)", sh(*base[:-1], base[-1] + "GetPercentage")) or [0, -1])[1])
        t = b - 15 if b > 40 else b + 15
        ipc("info", "setbrightness", str(t)); ok = wait(lambda: abs(rd() - t) <= 6, 4); got = rd(); ipc("info", "setbrightness", str(b)); time.sleep(0.8)
        check("system", "brightness slider works", ok, f"wanted {t}, got {got}"); check("system", "brightness back", abs(rd() - b) <= 6, f"{b} -> {rd()}")
    if i.get("night") is None:
        note("night light: not on this Cinnamon version, switch hidden")
    else:
        k = ("org.cinnamon.settings-daemon.plugins.color", "night-light-enabled"); o = gs(*k)
        ipc("info", "togglenight"); ok = wait(lambda: gs(*k) != o, 2); sh("gsettings", "set", *k, o); check("system", "night light switch", ok)
    bat = [d for d in os.listdir("/sys/class/power_supply") if d.startswith("BAT")] if os.path.isdir("/sys/class/power_supply") else []
    if bat:
        real = int(open(f"/sys/class/power_supply/{bat[0]}/capacity").read()); s = int(ipc("info", "battery") or -1)
        check("system", "battery level", abs(real - s) <= 3, f"bar {s}, real {real}")
    net = sh("nmcli", "-t", "-f", "TYPE,STATE", "device")
    want = "wifi" if re.search(r"^wifi:connected$", net, re.M) else None
    if re.search(r"^ethernet:connected$", net, re.M):
        want = "ethernet"
    if want:
        check("system", "network state", wait(lambda: ipc("info", "network") in (want, "ethernet", "wifi"), 3), f"bar {ipc('info', 'network')}, real {want}")
    reg = sh("gdbus", "call", "--session", "--timeout", "3", "--dest", "org.kde.StatusNotifierWatcher", "--object-path", "/StatusNotifierWatcher", "--method", "org.freedesktop.DBus.Properties.Get", "org.kde.StatusNotifierWatcher", "RegisteredStatusNotifierItems")
    check("system", "tray service runs", "@as" in reg or "[" in reg, "no StatusNotifierWatcher"); note(f"tray icons in the bar: {ipc('info', 'tray')}, registered: {reg.count('/StatusNotifierItem') or reg.count(chr(39)) // 2}")
    names = sh("gdbus", "call", "--session", "--timeout", "3", "--dest", "org.freedesktop.DBus", "--object-path", "/org/freedesktop/DBus", "--method", "org.freedesktop.DBus.ListNames")
    helper = sh("gdbus", "call", "--session", "--timeout", "3", "--dest", "org.freedesktop.DBus", "--object-path", "/org/freedesktop/DBus", "--method", "org.freedesktop.DBus.NameHasOwner", "org.x.StatusIconMonitor.rice_ml4w")
    check("system", "bar listens for Mint's own tray icons", "true" in helper)
    p = sh("pgrep", "-fc", "rice-headset watch").strip()
    check("system", "headset watcher runs", p.isdigit() and int(p) >= 1, p)
    note("headset: " + (ipc("info", "headset") or "?"))
    note("tray icons: " + "; ".join(l.replace("\t", ", ") for l in ipc("info", "traylist").splitlines()))
    x = len(set(re.findall(r"org\.x\.StatusIcon\.[\w.\-]+", names)))
    note(f"Mint (XApp) tray icons: {x}, shown in the bar: {ipc('info', 'xapptray')}, Cinnamon panel shows them too: {'yes' if len(re.findall('StatusIconMonitor', names)) > 1 else 'no'}")


def t_media():
    head("media and notes")
    if ipc("media", "status") != "nothing" or ipc("info", "playlist") != "0":
        note("something is playing or your playlist is not empty: media test skipped")
    else:
        f = os.path.join(tempfile.gettempdir(), "rice-selftest.wav")
        with wave.open(f, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(8000); w.writeframes(b"\0" * 8000 * 2 * 20)
        ipc("media", "openurl", "file://" + f)
        check("media", "built-in player plays", wait(lambda: ipc("media", "status").startswith("playing"), 6), ipc("media", "status").split(":")[0])
        key("super+p"); check("media", "Super+P pauses", wait(lambda: ipc("media", "status").startswith("paused"), 3), ipc("media", "status").split(":")[0])
        ipc("info", "clearplayer"); os.unlink(f)
        check("media", "player emptied", wait(lambda: ipc("media", "status") == "nothing", 3), "still loaded")
    s = ipc("notes", "status")
    check("media", "notes widget answers", s); note("notes: " + s)


def main():
    global conf0, SW, SH, PANEL
    if not ipc("overlay", "quiet", "false") == "" or not state():
        print("The ML4W style is not running: rice-ml4w enable"); return 1
    for i in (3, 2, 1):
        print(f"\rHands off mouse and keyboard for about 2 minutes ... {i} ", end="", flush=True); time.sleep(1)
    print()
    m = re.search(r"dimensions:\s+(\d+)x(\d+)", sh("xdpyinfo")); SW, SH = (int(m[1]), int(m[2])) if m else (1920, 1080)
    with open(CONF) as f:
        raw = f.read()
    conf0 = json.loads(raw); start = state(); PANEL = gs("org.cinnamon", "panels-enabled") not in ("[]", "@as []") and "false" in gs("org.cinnamon", "panels-autohide")
    log = STATE + "/logs/shell.log"; size = os.path.getsize(log) if os.path.exists(log) else 0
    pos = re.findall(r"[xy]:(\d+)", sh("xdotool", "getmouselocation"))[:2]
    only = sys.argv[1:]
    try:
        for f in (t_base, t_overlays, t_launch, t_dock, t_tiling, t_look, t_sound, t_media):
            if only and f.__name__[2:] not in only:
                continue
            try:
                f()
            except Exception as e:
                check("test", f"{f.__name__} ran through", False, f"{type(e).__name__}: {e}")
            ipc("overlay", "close")
    except KeyboardInterrupt:
        print("\nstopped")
    finally:
        for p in procs:
            p.terminate()
        # settings back
        with open(CONF + ".tmp", "w") as f:
            f.write(raw)
        os.replace(CONF + ".tmp", CONF)
        theme("refresh")
        if start.get("desktop") is not None:
            wm("workspace", str(start["desktop"] + 1)); time.sleep(0.5)
            if start.get("activeId"):
                wm("activate-id", str(start["activeId"]))
        if len(pos) == 2:
            sh("xdotool", "mousemove", *pos)
    head("log")
    err = set()
    if os.path.exists(log):
        with open(log, errors="replace") as f:
            f.seek(size if os.path.getsize(log) >= size else 0)
            err = {re.sub(r"/home/\S+/", "", l.strip())[:180] for l in f if re.search(r" ERROR|TypeError|ReferenceError|Binding loop|Unable to assign", l)}
    check("log", "no new errors", not err, " | ".join(sorted(err)[:4]))
    bad = [r for r in res if not r[2]]
    print(f"\n{len(res) - len(bad)} of {len(res)} ok" + "".join(f"\nFAIL {n}  ({d})" for _, n, _, d in bad))
    print("WYNIK: OK" if not bad else "WYNIK: BLAD")
    return 1 if bad else 0


sys.exit(main())
