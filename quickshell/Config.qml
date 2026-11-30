pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User settings from ~/.config/rice/rice.json (live-reloaded). Missing keys use defaults.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || "/tmp"
    readonly property string riceRoot: Quickshell.env("RICE_ROOT") || "/home/Userscripts/cinnamon-rice"
    readonly property string configDir: home + "/.config/rice"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/rice"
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
