# cinnamon-rice

A keyboard-driven, Hyprland-style desktop on top of **Linux Mint Cinnamon (X11)**: a
[Quickshell](https://quickshell.org) bar, launcher, dashboard and desktop widgets, plus an
auto-tiling helper. Cinnamon keeps running underneath (settings, notifications, lock screen,
OSDs), so nothing breaks. One command reverts everything.

Theme: Gruvbox Dark (same as alacritty/LazyVim). Fonts: JetBrainsMono Nerd Font.

![Desktop: bar, clock, media player and Trilium notes on an empty workspace](docs/desktop.png)

| Dashboard (`Super+A`) | Auto-tiling |
|---|---|
| ![Dashboard with calendar, media and notes](docs/dashboard.png) | ![Three tiled terminals](docs/tiling.png) |
| **Launcher (`Super+Space`)** | **All keys (`Super+/`)** |
| ![Launcher searching apps](docs/launcher.png) | ![Keybinding cheatsheet](docs/keys.png) |

<sub>Screenshots from a real laptop, made with `rice screenshot`: note text, what is playing and
window titles are blurred automatically. `docs/make-screenshots.sh` refreshes them.</sub>

## ML4W style (optional, separate)

[`ml4w/`](ml4w/) holds a second desktop in the style of [ML4W OS](https://ml4w.com/os/): own command, settings and
shortcuts, one command to try it and one to come back. It shares only the Quickshell build of this rice.

## Install

Needs Linux Mint 22.x (or another Ubuntu 24.04-based Cinnamon), the **Cinnamon X11** session,
x86_64 and 5 GB free.

```bash
git clone https://github.com/asti108/cinnamon-rice && cd cinnamon-rice && ./install.sh
```

* Checks the system, installs a few apt packages (asks for sudo once), copies the rice to
  `/home/Userscripts/cinnamon-rice` (set `RICE_DEST=/some/dir` to put it elsewhere), installs the
  font if missing. Running it again later updates the installed copy (and restarts a running rice).
* Builds Quickshell 0.3.2 **in the background** against a pinned Qt 6.10.1 from conda-forge
  (Mint 22's own Qt 6.4 is too old). ~400 MB download, 10-20 min, `nice 19`. Every input is
  pinned by hash (micromamba, packages, Quickshell commit, font). Temporary files are deleted
  afterwards; about 0.7 GB stays in `runtime/`.
* **Nothing on your desktop changes yet.** You get a notification when the build is done.

```bash
rice log -f install     # watch the build (Ctrl+C stops watching, not the build)
rice enable             # switch the desktop over (waits for the build if it is still running)
rice trilium            # connect the notes widget (copy a new ETAPI token in Trilium)
```

`rice` lives in `~/.local/bin`. If the shell does not find it yet (new folder, no re-login),
use `/home/Userscripts/cinnamon-rice/bin/rice`.

## What you get

| | |
|---|---|
| **Bar** | workspaces 1-10, tiling layout, active window, clock, now playing, tray, volume, network, battery, power |
| **Desktop widgets** | big clock, media card, notes card - drawn on the desktop under your windows (empty workspace or `Super+D`); click in to type |
| **Dashboard** `Super+A` | clock + calendar, large media player, two-pane notes, volume and tiling controls - above all windows |
| **Launcher** `Super+Space` | fuzzy app search · `=12*7` calculator · `>cmd` run · `n text` quick note · `?query` search Trilium |
| **Tiling** | new windows tile master/stack per workspace; layouts tall/grid/monocle; float any window; drag a tiled window onto another to swap |
| **Power menu** `Super+Esc` | lock / log out / suspend / reboot / shut down (log out, reboot, shut down need a second press) |

`Super+/` shows every keybinding. Main ones:

```
Super+Return terminal      Super+Space launcher     Super+A dashboard     Super+N new note
Super+Q close              Super+F fullscreen       Super+Shift+Space float/tile
Super+H/J/K/L or arrows    focus                    Super+Shift+H/J/K/L   move window
Super+T next layout        Super+Shift+T pause tiling   Super+-/= master size
Super+1..0 workspace       Super+Shift+1..0 send window there
Super+P play/pause         Super+, / Super+. previous/next     Super+M media panel
```

### Media widget

* **Now playing** controls whatever app plays (Firefox/YouTube, Feishin, Spotify, mpv, ...)
  via MPRIS: cover, seek, shuffle/repeat, volume, switch player, jump to the app.
* **Player** is a built-in player (Qt Multimedia/FFmpeg): open files (`O`), a folder (`D`)
  or a link (`U`), queue, shuffle/repeat, video right in the widget, `F` fullscreen.
  YouTube & co. work if `yt-dlp` is installed (`pipx install yt-dlp`).
* Starting one source pauses the other. `Super+P` / `Super+,` / `Super+.` act on whichever played last.
* Keys when the card is focused: `Space` play/pause, `←/→` seek (Shift = 30 s), `↑/↓` volume,
  `N/P` track, `1/2` switch tab.

### Notes widget (Trilium)

* New notes go into a **Desktop inbox** note in your Trilium (created once, label `#riceInbox`);
  every desktop note carries `#riceNote`, so you can move it anywhere in the tree.
* **Local first:** what you type is saved on this laptop immediately and pushed to Trilium a
  couple of seconds later, or as soon as Trilium is reachable again (status chip shows
  `offline · N queued`).
* **Never overwrites your work:** notes that were not written here, or that were edited in
  Trilium's rich editor, open read-only. If a desktop note changed in Trilium while you edited
  it, your version is saved as a separate "(desktop copy)".
* Simple Markdown: `# heading`, `- list`, `- [ ] to-do`, `**bold**`, `*italic*`, `` `code` ``,
  `[link](https://…)` - stored as normal Trilium text notes.
* Keys: `Ctrl+N` new, `Ctrl+F` search all of Trilium, `Ctrl+S` sync now, `Ctrl+↑/↓` browse,
  `Ctrl+O` open in Trilium, delete needs two presses (goes to Trilium's trash).
* The token lives in `~/.config/rice/trilium.token` (mode 600) and is never printed.
* **Connecting (`rice trilium [URL]`):** finds your server (the URL already set up, the one your
  Trilium app syncs with, or a Tailscale machine you list in `rice.json` as
  `"trilium": {"hosts": ["my-server"], "port": 8451}`), opens Trilium in the browser if needed and tells you where to
  create the token. Just **copy** the token in Trilium - it is picked up from the clipboard by itself
  and the clipboard is emptied afterwards (pasting + Enter works too). Text that is not a token is
  refused, extra pasted lines never run as commands, and a token is only saved once Trilium accepts it.
* **Trilium app on this laptop** (Flatpak, AppImage, snap, .deb or a browser web-app shortcut) is
  found through its menu entry. A token made in an app that syncs with your server is waited for
  until the sync brings it over. `Ctrl+O` / the open button opens the app when it shows the same
  notes, otherwise Trilium in the browser.

## Commands

```
rice enable | disable          switch to the rice / back to your previous Cinnamon setup
rice start | stop | restart | status
rice log [-f] shell|wm|install
rice trilium [URL]             (re)connect Trilium
rice trilium-open [NOTE_ID]    open Trilium (desktop app, or the web version)
rice keys                      re-apply keybindings after editing cinnamon/keybinds.json
rice panel on|off              show Cinnamon's panel / let it auto-hide (default: auto-hide)
rice doctor                    check everything
rice screenshot [FILE] [--raw] PNG of the screen, notes/media/window titles blurred (~/Pictures)
rice uninstall
```

## Configuration

* `~/.config/rice/rice.json` - terminal, Trilium URL (+ optional tailnet `hosts`), music folder, 24 h clock, desktop widgets on/off (live reload)
* `~/.config/rice/wm.json` - gaps, master ratio, default layout, apps that always float (`rice restart` after editing)
* `cinnamon/keybinds.json` - all keybindings (then `rice keys`)
* `quickshell/Theme.qml` - colours, fonts, sizes (saved changes show up immediately)

## Good to know

* Needs the normal **Cinnamon (X11)** session. Cinnamon's Wayland session is not supported by Quickshell's X11 backend.
* Cinnamon's own panel stays, auto-hidden at the bottom edge: it hosts old-style tray icons
  (XEmbed/XApp, e.g. mintupdate) that the bar cannot show. Modern tray icons (KDE Connect,
  caffeine, Linphone, Electron apps) appear in the bar. `rice panel on` keeps it visible.
* Hardware media keys keep going to MPRIS apps through Cinnamon; use `Super+P`/`,`/`.` for the built-in player.
* `rice enable` changes only these Cinnamon settings, and remembers the old value of each one:
  theme (Mint-Y-Dark-Orange), wallpaper, 10 workspaces, no workspace OSD, no edge-snapping and
  auto-maximize (the tiler does that), `Super`+drag moves windows, no desktop icons, panel auto-hide,
  the window list's Super+number shortcuts off, and the keybindings above (Cinnamon shortcuts that
  used the same keys are moved out of the way). `rice disable` restores exactly those values.

## Uninstall

```bash
rice uninstall        # or: /home/Userscripts/cinnamon-rice/uninstall.sh   (--keep keeps the files)
```

Restores Cinnamon, exports any notes that never reached Trilium to `~/rice-unsynced-notes-*.md`,
deletes the token file (also delete the token in Trilium: Options → ETAPI), removes the rice.

## Layout of this folder

```
install.sh / uninstall.sh   installer, remover
bin/rice                    control CLI          bin/rice-session   autostart supervisor (restarts crashed parts, logs)
bin/rice-wm                 tiler + state daemon bin/rice-ipc       keybinding -> Quickshell IPC
cinnamon/                   rice-cinnamon (apply/restore settings), keybinds.json
quickshell/                 the shell (QML)      build/             pinned versions and lockfiles
share/                      wallpaper, wm.json example               tests/  converter tests, Trilium mock
docs/                       screenshots + make-screenshots.sh
```

## License

MIT - see [LICENSE](LICENSE). Quickshell (LGPL-3.0) and the JetBrainsMono Nerd Font (OFL-1.1) are downloaded at install time, not included here.
