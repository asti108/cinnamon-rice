import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import qs.services

// Targets for keybindings: `rice-ipc <target> <function>`.
// Note: function names must not be show/call/wait/listen/prop (they clash with qs subcommands).
Scope {
    IpcHandler {
        target: "launcher"
        function toggle(): void { Shell.toggle("launcher"); }
        function open(): void { Shell.open("launcher"); }
        function run(): void { Shell.launcherText = ">"; Shell.open("launcher"); }
        function note(): void { Shell.launcherText = "n "; Shell.open("launcher"); }
        function search(text: string): void { Shell.launcherText = text; Shell.open("launcher"); }
    }
    IpcHandler {
        target: "dashboard"
        function toggle(): void { Shell.dashboardFocus = "notes"; Shell.toggle("dashboard"); }
        function media(): void { Shell.dashboardFocus = "media"; Shell.open("dashboard"); }
        function notes(): void { Shell.dashboardFocus = "notes"; Shell.open("dashboard"); }
        function newnote(): void { Shell.dashboardFocus = "newnote"; Shell.open("dashboard"); }
    }
    IpcHandler {
        target: "power"
        function toggle(): void { Shell.toggle("power"); }
    }
    IpcHandler {
        target: "keys"
        function toggle(): void { Shell.toggle("keys"); }
    }
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { Shell.toggle("wallpaper"); }
    }
    IpcHandler {
        target: "carousel"
        function toggle(): void { Shell.toggle("carousel"); }
    }
    IpcHandler {
        target: "calendar"
        function toggle(): void { Shell.toggle("calendar"); }
    }
    IpcHandler {
        target: "bar"
        function toggle(): void { Shell.barVisible = !Shell.barVisible; }
    }
    IpcHandler {
        target: "dock"
        function toggle(): void { Shell.dockVisible = !Shell.dockVisible; }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { Shell.toggle("settings"); }
    }
    IpcHandler {
        target: "overlay"
        function close(): void { Shell.close(); }
        function current(): string { return Shell.overlay; }
        // for screenshot runs: overlays open without taking keyboard focus
        function quiet(on: bool): void { Shell.quiet = on; }
    }
    IpcHandler {
        target: "desktop"
        function toggle(): void { Shell.desktopVisible = !Shell.desktopVisible; }
        function on(): void { Shell.desktopVisible = true; }
        function off(): void { Shell.desktopVisible = false; }
    }
    IpcHandler {
        target: "privacy"
        // screen rectangles of personal content, for `rice-ml4w screenshot`
        function rects(): string { return Privacy.rects(); }
    }
    IpcHandler {       // for `rice-ml4w selftest`
        target: "info"
        function volume(): string { return String(Audio.volume); }
        function hardware(): string { return JSON.stringify({ sinks: Hardware.sinks.length, brightness: Hardware.brightness, night: Hardware.nightLightAvailable ? Hardware.nightLight : null }); }
        function setbrightness(p: int): void { Hardware.setBrightness(p); }
        function togglenight(): void { Hardware.toggleNight(); }
        function battery(): string { const d = UPower.displayDevice; return d && d.isLaptopBattery ? String(Math.round(d.percentage * 100)) : ""; }
        function network(): string { return Net.kind; }
        function tray(): string { return String(SystemTray.items.values.length); }
        // one line per tray icon: shown|hidden, name, icon, what it can do (no tooltips: they can hold private text)
        function traylist(): string {
            const base = s => String(s || "-").split("?")[0].split("/").pop() || "-";
            const row = (h, n, i, w) => [h ? "hidden" : "shown", n || "-", base(i), w].join("\t");
            return SystemTray.items.values.map(i => row(Config.trayHidden([i.id, i.title, i.icon]), i.id, i.icon, i.onlyMenu ? "menu only" : i.hasMenu ? "click, menu" : "click"))
                .concat(XappTray.items.map(i => row(Config.trayHidden([i.id, i.name, i.icon]), i.id.split(" ")[0].replace("org.x.StatusIcon.", "") , i.icon, "Mint icon"))).join("\n");
        }
        function headset(): string { return Headset.connected ? Headset.mode : "none"; }
        function xapptray(): string { return String(XappTray.items.length); }
        function playlist(): string { return String(Player.playlist.length); }
        function clearplayer(): void { Player.clear(); }
    }
    IpcHandler {
        target: "media"
        function playpause(): void { Media.playPause(); }
        function next(): void { Media.next(); }
        function previous(): void { Media.previous(); }
        function cycle(): void { Media.cycle(); }
        function openfile(): void { Player.openFiles(); }
        function openurl(url: string): void { Player.openUrl(url); }
        function fullscreen(): void { if (Player.hasVideo) Shell.toggle("video"); }
        function status(): string {
            if (Media.localActive && Player.hasMedia) return (Player.playing ? "playing" : "paused") + " (built-in): " + Player.trackTitle;
            const p = Media.active;
            return p ? (p.isPlaying ? "playing" : "paused") + " (" + p.identity + "): " + p.trackTitle : "nothing";
        }
    }
    IpcHandler {
        target: "notes"
        function add(text: string): void { Trilium.quickNote(text); }
        function sync(): void { Trilium.connect(); }
        function status(): string { return Trilium.status + ", " + Trilium.pending + " pending"; }
    }
}
