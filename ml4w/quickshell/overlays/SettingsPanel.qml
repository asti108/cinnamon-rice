import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.common
import qs.services

// Super+S: quick settings in a sidebar on the right.
Overlay {
    id: st
    name: "settings"
    dim: false
    onOverlayOpened: { content.forceActiveFocus(); Hardware.refresh(); }
    // the slider writes the setting once it rests, not for every pixel
    property real opacityDrag: -1
    readonly property real opacityNow: opacityDrag >= 0 ? opacityDrag : Config.opacity
    Timer { id: opacityTimer; interval: 200; onTriggered: { Shell.style("opacity", st.opacityDrag.toFixed(2)); opacityDone.restart(); } }
    Timer { id: opacityDone; interval: 600; onTriggered: st.opacityDrag = -1 }

    component Section: Txt { color: Theme.accent; font.bold: true; Layout.topMargin: 8 }
    component Level: RowLayout {
        id: lv
        property string icon: ""
        property bool muted: false
        property int value: 0
        signal iconClicked()
        signal changed(int v)
        Layout.fillWidth: true
        spacing: 8
        IconButton { icon: lv.icon; size: 28; fg: lv.muted ? Theme.bg4 : Theme.accent; onClicked: lv.iconClicked() }
        SeekBar { Layout.fillWidth: true; value: lv.value / 100; onSeek: f => lv.changed(Math.round(f * 100)) }
        Txt { text: lv.value + "%"; color: Theme.fg3; font.pixelSize: Theme.fontSmall; Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight }
    }

    Card {
        id: content
        focus: true
        Keys.onEscapePressed: Shell.close()
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: Theme.barMargin + 2 }
        width: 330
        color: Theme.surfaceHi
        Flickable {
            anchors.fill: parent
            anchors.margins: 16
            contentHeight: col.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: col
                width: parent.width
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    IconButton { icon: Theme.light ? Icons.sun : Icons.moon; size: 32; fg: Theme.accent; onClicked: Shell.style("toggle") }
                    IconButton { icon: Icons.image; size: 32; fg: Theme.accent; onClicked: Shell.open("wallpaper") }
                    IconButton { icon: Icons.lock; size: 32; fg: Theme.accent; onClicked: { Shell.close(); Quickshell.execDetached(["cinnamon-screensaver-command", "--lock"]); } }
                    IconButton { icon: Icons.power; size: 32; fg: Theme.accent; onClicked: Shell.open("power") }
                    Item { Layout.fillWidth: true }
                    PillButton { text: "Keys"; onClicked: Shell.open("keys") }
                    IconButton { icon: Icons.close; size: 32; onClicked: Shell.close() }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    PillButton { Layout.fillWidth: true; text: "Dashboard"; onClicked: Shell.open("dashboard") }
                    PillButton { Layout.fillWidth: true; text: "Cinnamon settings"; onClicked: { Shell.closeForLaunch(); Quickshell.execDetached(["cinnamon-settings"]); } }
                }

                Section { text: "Sound"; visible: Audio.available || Hardware.mic >= 0 }
                Level { visible: Audio.available; icon: Audio.muted ? Icons.volOff : Icons.volHigh; muted: Audio.muted; value: Audio.volume; onIconClicked: Audio.toggleMute(); onChanged: v => Audio.setVolume(v) }
                Level { visible: Hardware.mic >= 0; icon: Hardware.micMuted ? Icons.micOff : Icons.mic; muted: Hardware.micMuted; value: Math.max(0, Hardware.mic); onIconClicked: Hardware.toggleMic(); onChanged: v => Hardware.setMic(v) }

                RowLayout {
                    visible: Headset.connected
                    Layout.fillWidth: true
                    spacing: 6
                    Txt { text: Headset.label; Layout.fillWidth: true; elide: Text.ElideRight }
                    PillButton { text: "Music"; active: Headset.mode === "music"; onClicked: Headset.set("music") }
                    PillButton { visible: Headset.canCall; text: "Call"; active: Headset.mode === "call"; onClicked: Headset.set("call") }
                }
                Repeater {
                    model: Hardware.sinks.length > 1 ? Hardware.sinks : []
                    delegate: PillButton {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.maximumWidth: col.width
                        text: modelData.label
                        active: modelData.name === Hardware.sink
                        onClicked: Hardware.setSink(modelData.name)
                    }
                }

                Section { text: "Screen"; visible: Hardware.brightness >= 0 || Hardware.nightLightAvailable }
                Level { visible: Hardware.brightness >= 0; icon: Icons.brightness; value: Math.max(0, Hardware.brightness); onChanged: v => Hardware.setBrightness(v) }
                Toggle { Layout.fillWidth: true; visible: Hardware.nightLightAvailable; label: "Night light"; on: Hardware.nightLight; onToggled: Hardware.toggleNight() }

                Section { text: "Appearance" }
                Toggle { Layout.fillWidth: true; label: "Dark mode"; on: !Theme.light; onToggled: Shell.style("toggle") }
                Toggle { Layout.fillWidth: true; label: "Colours from wallpaper"; on: Config.fromWallpaper; onToggled: Shell.style("colors", Config.fromWallpaper ? "off" : "on") }
                Txt { text: "Opacity"; Layout.topMargin: 2 }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    SeekBar { Layout.fillWidth: true; value: (st.opacityNow - 0.5) / 0.5; onSeek: f => { st.opacityDrag = 0.5 + f * 0.5; opacityTimer.restart(); } }
                    Txt { text: Math.round(st.opacityNow * 100) + "%"; color: Theme.fg3; font.pixelSize: Theme.fontSmall; Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Txt { text: "Bar"; Layout.fillWidth: true }
                    PillButton { text: "Pill"; active: Config.barMode === "pill"; onClicked: Shell.style("bar", "pill") }
                    PillButton { text: "Island"; active: Config.barMode === "expanded"; onClicked: Shell.style("bar", "expanded") }
                    PillButton { text: "Full"; active: Config.barMode === "fullwidth"; onClicked: Shell.style("bar", "fullwidth") }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Txt { text: "Dock"; Layout.fillWidth: true }
                    PillButton { text: "Auto"; active: Config.dock === "auto"; onClicked: Shell.style("dock", "auto") }
                    PillButton { text: "Always"; active: Config.dock === "always"; onClicked: Shell.style("dock", "always") }
                    PillButton { text: "Off"; active: Config.dock === "off"; onClicked: Shell.style("dock", "off") }
                }

                Section { text: "Desktop" }
                Toggle { Layout.fillWidth: true; label: "Media and notes widgets"; on: Config.desktopWidgets; onToggled: Shell.style("widgets", Config.desktopWidgets ? "off" : "on") }
                Toggle { Layout.fillWidth: true; visible: Wm.online; label: "Auto-tiling"; on: !Wm.paused; onToggled: Wm.command("pause") }
                RowLayout {
                    visible: Wm.online
                    Layout.fillWidth: true
                    spacing: 6
                    Txt { text: "Layout"; Layout.fillWidth: true }
                    PillButton { text: "Tall"; active: Wm.layout === "tall"; onClicked: Wm.command("tile tall") }
                    PillButton { text: "Grid"; active: Wm.layout === "grid"; onClicked: Wm.command("tile grid") }
                    PillButton { text: "Mono"; active: Wm.layout === "monocle"; onClicked: Wm.command("tile monocle") }
                }

                Section { text: "Way back" }
                PillButton {
                    Layout.fillWidth: true
                    property bool sure: false
                    text: sure ? "Click again to go back" : "Return to the previous desktop"
                    onClicked: { if (!sure) { sure = true; unsure.restart(); } else { Shell.close(); Quickshell.execDetached(["setsid", "-f", Config.bin("rice-ml4w"), "back"]); } }
                    Timer { id: unsure; interval: 4000; onTriggered: parent.sure = false }
                }
            }
        }
    }
}
