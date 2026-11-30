pragma Singleton
import QtQuick
import Quickshell

// Gruvbox Dark (matches alacritty / LazyVim). Change colours here only.
Singleton {
    readonly property color bg0h: "#1d2021"
    readonly property color bg0: "#282828"
    readonly property color bg1: "#3c3836"
    readonly property color bg2: "#504945"
    readonly property color bg3: "#665c54"
    readonly property color bg4: "#7c6f64"
    readonly property color fg0: "#fbf1c7"
    readonly property color fg: "#ebdbb2"
    readonly property color fg2: "#d5c4a1"
    readonly property color fg3: "#bdae93"
    readonly property color fg4: "#a89984"
    readonly property color gray: "#928374"
    readonly property color red: "#fb4934"
    readonly property color green: "#b8bb26"
    readonly property color yellow: "#fabd2f"
    readonly property color blue: "#83a598"
    readonly property color purple: "#d3869b"
    readonly property color aqua: "#8ec07c"
    readonly property color orange: "#fe8019"

    readonly property color accent: yellow
    readonly property color accent2: orange
    readonly property color surface: Qt.rgba(0x28 / 255, 0x28 / 255, 0x28 / 255, 0.94)
    readonly property color surfaceHi: Qt.rgba(0x3c / 255, 0x38 / 255, 0x36 / 255, 0.96)
    readonly property color scrim: Qt.rgba(0x1d / 255, 0x20 / 255, 0x21 / 255, 0.55)
    readonly property color border: Qt.rgba(0xeb / 255, 0xdb / 255, 0xb2 / 255, 0.08)

    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property string fontProse: "JetBrainsMono Nerd Font Propo"
    readonly property int fontSize: 13
    readonly property int fontSmall: 11
    readonly property int fontBig: 16

    readonly property int radius: 12
    readonly property int radiusSmall: 8
    readonly property int gap: 10
    readonly property int barHeight: 34
    readonly property int barMargin: 6
    readonly property int anim: 160
}
