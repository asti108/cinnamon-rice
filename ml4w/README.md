# ML4W style for Cinnamon

The look and behaviour of [ML4W OS](https://ml4w.com/os/) (Hyprland dotfiles by Stephan Raabe) on Linux Mint's normal
Cinnamon desktop. Written from scratch after reading how ML4W works; contains no ML4W code or artwork (ML4W is GPL-3,
this is MIT). The bundled Fira Sans font is under the SIL Open Font License ([share/fonts/OFL.txt](share/fonts/OFL.txt)).

![launcher, wallpaper list, sidebar, light mode](docs/ml4w.jpg)

## Use

```bash
./bin/rice-check      # read-only: ready? what would change?
./install.sh          # no sudo, no packages, no downloads; the desktop does not change yet
rice-ml4w try         # switch for 10 minutes, then it goes back by itself ...
rice-ml4w keep        # ... unless you keep it
rice-ml4w back        # return to exactly the desktop you had before
```

`back` also works from a text console (Ctrl+Alt+F3, log in, `rice-ml4w back`, Ctrl+Alt+F7) and as a button in the
sidebar. It happens by itself when the bar does not come up, keeps crashing, or you start the Gruvbox rice.
`rice-ml4w back --hard` additionally reloads the full copy of the settings saved at the switch.

## Separate from the Gruvbox rice

| | Gruvbox | ML4W |
|---|---|---|
| files | `/home/Userscripts/cinnamon-rice` | `/home/Userscripts/cinnamon-rice-ml4w` |
| command | `rice` | `rice-ml4w` |
| settings, state | `~/.config/rice`, `~/.local/state/rice` | `~/.config/rice-ml4w`, `~/.local/state/rice-ml4w` |

Shared on purpose: the Quickshell build (so do not uninstall the Gruvbox rice while using this one), the notes and the
Trilium token. Only one of the two runs at a time.

## What ML4W uses, and what does the job here

| ML4W OS | here |
|---|---|
| Hyprland (Wayland tiling) | Cinnamon's Muffin (X11) + `rice-wm`: tall, grid, monocle |
| Quickshell bar, sidebar, wallpaper list, carousel, calendar | Quickshell, own implementation; bar modes pill / expanded / fullwidth |
| ml4w-dock, ml4w-powermenu, rofi / walker | dock, power menu and launcher in the same Quickshell process |
| matugen (Material colours from the wallpaper) | `rice-style`, plus the closest Mint-Y window theme |
| awww (wallpaper daemon) | Cinnamon's own background |
| swaync, nm-applet, polkit agent, hyprlock, hypridle | Cinnamon's own notifications, applets and lock screen |
| hyprsunset, brightnessctl, wpctl | Cinnamon's night light and brightness service, `pactl` |
| kitty, oh-my-posh, zsh, btop themes | not touched: your terminal and shell stay as they are |

Left out: window blur and animations (Muffin cannot), power-profiles-daemon (would fight TUXEDO Control Center),
clipboard history (would write everything you copy, passwords included, to disk), and the ML4W
installer itself (adds PPAs, replaces packages, builds as root).

## Shortcuts

ML4W's defaults where they make sense, plus the Gruvbox rice's `h j k l`. `Super+/` shows all.

| | |
|---|---|
| `Super+W`, `Super+Ctrl+W`, `Super+Shift+W` | wallpaper carousel, list, random |
| `Super+Shift+M` | dark / light |
| `Super+S` or `Super+Ctrl+S`, `Super+Ctrl+C` | sidebar, calendar |
| `Super+Space` or `Super+Ctrl+Enter` | launcher |
| `Super+Ctrl+P`, `Super+Ctrl+L` | power menu, lock |
| `Super+T`, `Super+M`, `Super+F`, `Super+G` | float, maximize, fullscreen, next layout |
| `Super+arrows`, `+Shift`, `+Alt` | focus, resize, move |
| `Super+Ctrl+B`, `Super+Ctrl+D` | hide bar, hide dock |
| right click on a dock icon | menu: windows, app actions, keep in dock, close |

Different from the Gruvbox rice: `Super+M` (media panel is `Super+Alt+M`), `Super+T` (next layout is `Super+G`),
`Super+Shift+arrows` (moving is `Super+Alt+arrows`).

## Settings

`rice-ml4w theme help`, the sidebar, or `~/.config/rice-ml4w/rice.json` (`"dockApps": ["firefox", "Alacritty", "nemo"]`).
Wallpapers come from `~/Pictures/wallpaper(s)`, the included ones, `/usr/share/backgrounds` and `rice-ml4w theme folder DIR`.

## Files opens slowly or not at all

Files waits for gvfs (rubbish bin, drives) before it shows a window. When you open it from the dock, the launcher or
with Super+E and no window comes within 9 seconds, `rice-files` restarts the hanging gvfs helper and writes its name to
`rice-ml4w log launch`. `rice-ml4w filecheck` measures the rest.

## Bluetooth headset

The Bluetooth icon in the bar opens the Bluetooth manager; it is blue while a headset is connected. Mint's own icon is
hidden so there is only one (`rice-ml4w tray show blueman` brings it back). A headset that connects in telephone quality
is switched to music quality, or to the profile you last chose in the Bluetooth manager - except while an app records.
The sidebar (Super+S) has a Music / Call switch. Connected but silent? `rice-ml4w headset repair` pairs it again.
