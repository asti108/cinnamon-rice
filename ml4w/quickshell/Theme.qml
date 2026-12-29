pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Material-like colours generated from the wallpaper by bin/rice-style (palette.json).
// The values below are only used until that file exists.
Singleton {
    id: root
    readonly property bool light: root.mode === "light"
    property var pal: ({})
    property string mode: "dark"
    function c(name, fallback) { return root.pal[name] || fallback; }

    FileView {
        id: file
        path: Config.stateDir + "/palette.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const p = JSON.parse(text());
                if (p && p.colors) { root.pal = p.colors; root.mode = p.mode || "dark"; }
            } catch (e) { console.warn("palette.json is not valid JSON:", e); }
        }
    }
    // Fira Sans, as in ML4W OS, is loaded from our own folder: nothing is installed system-wide
    FontLoader { id: fira; source: "file://" + Config.riceRoot + "/share/fonts/FiraSans-Regular.ttf" }
    FontLoader { source: "file://" + Config.riceRoot + "/share/fonts/FiraSans-Medium.ttf" }
    FontLoader { source: "file://" + Config.riceRoot + "/share/fonts/FiraSans-Bold.ttf" }

    readonly property color bg0h: c("bg0h", "#010d0d")
    readonly property color bg0: c("bg0", "#051515")
    readonly property color bg1: c("bg1", "#132424")
    readonly property color bg2: c("bg2", "#233434")
    readonly property color bg3: c("bg3", "#374949")
    readonly property color bg4: c("bg4", "#667978")
    readonly property color fg0: c("fg0", "#eaf9f8")
    readonly property color fg: c("fg", "#d9e8e8")
    readonly property color fg2: c("fg2", "#c6d4d4")
    readonly property color fg3: c("fg3", "#afbebe")
    readonly property color fg4: c("fg4", "#9dabab")
    readonly property color gray: c("gray", "#7c8989")
    readonly property color red: c("red", "#fb9890")
    readonly property color green: c("green", "#7ccd8e")
    readonly property color yellow: c("yellow", "#d7b355")
    readonly property color blue: c("blue", "#69dddc")
    readonly property color purple: c("purple", "#99cefb")
    readonly property color aqua: c("aqua", "#69dddc")
    readonly property color orange: c("orange", "#f2a26a")

    readonly property color accent: c("accent", "#69dddc")
    readonly property color accent2: c("accent2", "#99cefb")
    readonly property color surface: Qt.alpha(bg0h, Config.opacity)
    readonly property color surfaceHi: Qt.alpha(bg0h, Math.max(0.94, Config.opacity))
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.6)
    readonly property color border: Qt.alpha(accent, light ? 0.7 : 0.55)
    // selected row / item: filled with the accent
    readonly property color sel: accent
    readonly property color selText: bg0h
    readonly property color selText2: Qt.alpha(bg0h, 0.75)

    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property string fontUi: fira.status === FontLoader.Ready ? fira.name : font
    readonly property string fontProse: fontUi
    readonly property int fontSize: 13
    readonly property int fontSmall: 11
    readonly property int fontBig: 16

    readonly property int radius: 12
    readonly property int radiusSmall: 8
    readonly property int gap: 10
    readonly property int barHeight: 40
    readonly property int barMargin: 8
    readonly property int anim: 160
}
