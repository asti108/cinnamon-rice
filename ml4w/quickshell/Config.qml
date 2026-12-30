pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User settings from ~/.config/rice-ml4w/rice.json (live-reloaded). Missing keys use defaults.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || "/tmp"
    readonly property string riceRoot: Quickshell.env("RICE_ROOT") || "/home/Userscripts/cinnamon-rice-ml4w"
    readonly property string configDir: home + "/.config/rice-ml4w"
    // notes and the Trilium token are shared with the Gruvbox rice, so switching never hides a note
    readonly property string sharedConfigDir: home + "/.config/rice"
    readonly property string sharedStateDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/rice"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/rice-ml4w"
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"

    property var data: ({})
    property bool ready: false

    readonly property string terminal: str(data.terminal, "x-terminal-emulator")
    readonly property string fileManager: str(data.fileManager, "nemo")
    readonly property string triliumUrl: str(data.trilium && data.trilium.url, "").replace(/\/+$/, "")
    readonly property string triliumInboxTitle: str(data.trilium && data.trilium.inboxTitle, "Desktop inbox")
    readonly property string musicDir: expand(str(data.media && data.media.musicDir, "~/Music"))
    readonly property string videoDir: expand(str(data.media && data.media.videoDir, "~/Videos"))
    readonly property bool desktopWidgets: data.desktop === undefined || data.desktop.widgets !== false
    readonly property var look: (data.ml4w && typeof data.ml4w === "object") ? data.ml4w : ({})
    readonly property real opacity: typeof look.opacity === "number" ? Math.max(0.5, Math.min(1, look.opacity)) : 0.9
    readonly property bool fromWallpaper: look.fromWallpaper !== false
    readonly property string dock: ["always", "off"].indexOf(look.dock) >= 0 ? look.dock : "auto"
    readonly property string barMode: ["pill", "fullwidth"].indexOf(look.bar) >= 0 ? look.bar : "expanded"
    readonly property var dockApps: Array.isArray(data.dockApps) ? data.dockApps : []
    // tray icons left out of the bar: part of the app's name or icon name (rice-ml4w tray)
    readonly property var trayHide: Array.isArray(data.trayHide) ? data.trayHide : ["mintreport", "xsi-run"]
    readonly property var trayShow: Array.isArray(data.trayShow) ? data.trayShow : []
    function trayHidden(names): bool {
        const all = names.map(n => String(n || "").toLowerCase());
        const hit = list => list.some(h => h && all.some(n => n.indexOf(String(h).toLowerCase()) >= 0));
        // blueman: the bar has its own Bluetooth button
        return !hit(trayShow) && hit(trayHide.concat(["blueman"]));
    }
    readonly property string wallpaper: str(look.wallpaper, "")
    readonly property bool use24h: data.clock24h !== false

    function str(v, d) { return (typeof v === "string" && v.length) ? v : d; }
    function expand(p) { return p.startsWith("~/") ? home + p.slice(1) : p; }
    function bin(name) { return riceRoot + "/bin/" + name; }

    FileView {
        id: file
        path: root.configDir + "/rice.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                root.data = (parsed && typeof parsed === "object") ? parsed : ({});
            } catch (e) {
                console.warn("rice.json is not valid JSON, using defaults:", e);
                root.data = ({});
            }
            root.ready = true;
        }
        onLoadFailed: { root.data = ({}); root.ready = true; }
    }
}
