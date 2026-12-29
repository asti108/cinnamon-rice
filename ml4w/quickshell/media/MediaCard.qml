import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs
import qs.common
import qs.services

// Media widget: "Now playing" (MPRIS, any app) and "Player" (built-in) tabs.
ClippingRectangle {
    id: card
    property bool large: false
    property int prio: 1
    property bool live: true
    property bool solid: false
    property string tab: Media.localActive && Player.hasMedia ? "local" : "mpris"

    color: solid ? Theme.bg0 : Theme.surface
    radius: Theme.radius
    border.color: activeFocus ? Theme.accent : Theme.border
    border.width: 1
    focus: true
    activeFocusOnTab: true

    Connections {
        target: Player
        function onPlayingChanged() { if (Player.playing) card.tab = "local"; }
    }
    Connections {
        target: Media
        function onActiveChanged() { if (Media.active && Media.active.isPlaying && !Player.playing) card.tab = "mpris"; }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 10
            Layout.bottomMargin: 0
            spacing: 6
            Repeater {
                model: [{ id: "mpris", label: "Now playing", icon: Icons.headphones }, { id: "local", label: "Player", icon: Icons.tvPlay }]
                delegate: Rectangle {
                    id: tabBtn
                    required property var modelData
                    readonly property bool sel: card.tab === modelData.id
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: tabRow.implicitWidth + 18
                    radius: 13
                    color: sel ? Theme.bg2 : (tabHover.hovered ? Theme.bg1 : "transparent")
                    HoverHandler { id: tabHover }
                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 6
                        Glyph { text: tabBtn.modelData.icon; size: 14; color: tabBtn.sel ? Theme.accent : Theme.fg4 }
                        Txt { text: tabBtn.modelData.label; color: tabBtn.sel ? Theme.fg : Theme.fg4; font.pixelSize: Theme.fontSmall + 1 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.tab = tabBtn.modelData.id }
                }
            }
            Item { Layout.fillWidth: true }
            Txt {
                visible: card.large
                text: "Space play · ←/→ seek · ↑/↓ volume · N/P track · 1/2 tabs"
                color: Theme.bg4
                font.pixelSize: Theme.fontSmall
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            NowPlaying {
                id: np
                anchors.fill: parent
                large: card.large
                visible: card.tab === "mpris"
            }
            LocalPlayer {
                id: local
                anchors.fill: parent
                large: card.large
                prio: card.prio
                live: card.live && card.tab === "local"
                visible: card.tab === "local"
            }
        }
    }

    Keys.onPressed: e => {
        if (e.key === Qt.Key_1) { card.tab = "mpris"; e.accepted = true; return; }
        if (e.key === Qt.Key_2) { card.tab = "local"; e.accepted = true; return; }
        e.accepted = card.tab === "mpris" ? np.key(e) : local.key(e);
    }
    TapHandler { onTapped: card.forceActiveFocus() }
}
