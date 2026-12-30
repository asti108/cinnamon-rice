import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.common
import qs.services

// One centred, outlined island. Modes as in ML4W OS (rice-ml4w theme bar ...):
//   pill       workspaces and clock; the rest opens while the mouse is over it
//   expanded   always open
//   fullwidth  edge to edge, no gap, border or rounded corners
Item {
    id: root
    required property var barWindow
    readonly property bool full: Config.barMode === "fullwidth"
    readonly property bool open: Config.barMode !== "pill" || over.hovered || linger.running
    Timer { id: linger; interval: 400 }

    component Sep: Rectangle { implicitWidth: 1; implicitHeight: 18; color: Theme.bg2 }

    Rectangle {
        id: island
        anchors.top: parent.top
        anchors.topMargin: root.full ? 0 : Theme.barMargin
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.full ? parent.width : leftRow.width + clock.width + rightRow.width + 32 + 28
        clip: true
        Behavior on width { enabled: Config.barMode === "pill"; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        HoverHandler { id: over; onHoveredChanged: if (!hovered) linger.restart() }
        height: Theme.barHeight
        radius: root.full ? 0 : Theme.radius
        color: Theme.surface
        border.color: Theme.border
        border.width: root.full ? 0 : 1

        RowLayout {
            id: leftRow
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            IconButton { visible: root.open; icon: Icons.image; size: 26; iconSize: 15; fg: Theme.accent; onClicked: Shell.toggle("carousel"); onRightClicked: Shell.style("random") }
            Sep { visible: root.open }
            Workspaces {}
            LayoutIndicator { visible: root.open && Wm.online; fg: Wm.paused ? Theme.orange : Theme.accent }
            Sep { visible: root.open }
            IconButton { visible: root.open; icon: Icons.apps; size: 26; iconSize: 15; fg: Theme.accent; onClicked: Shell.toggle("launcher") }
        }

        Item {
            id: clock
            x: root.full ? Math.round((parent.width - width) / 2) : leftRow.x + leftRow.width + 16
            width: Math.max(time.implicitWidth, day.implicitWidth) + 4
            height: parent.height
            SystemClock { id: sc; precision: SystemClock.Minutes }
            Column {
                anchors.centerIn: parent
                Txt {
                    id: time
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(sc.date, Config.use24h ? "HH:mm" : "h:mm AP")
                    color: Theme.accent
                    font.bold: true
                    font.pixelSize: 15
                }
                Txt {
                    id: day
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(sc.date, "ddd, d MMM")
                    color: Theme.fg3
                    font.pixelSize: 10
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => { if (m.button === Qt.RightButton) { Shell.dashboardFocus = "notes"; Shell.toggle("dashboard"); } else Shell.toggle("calendar"); }
            }
        }

        RowLayout {
            id: rightRow
            x: root.full ? parent.width - width - 14 : clock.x + clock.width + 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            RowLayout {
                visible: root.open
                spacing: 10
                MediaMini { Layout.maximumWidth: 170 }
                Tray { barWindow: root.barWindow }
                NetWidget {}
                IconButton { icon: Icons.bluetooth; size: 24; iconSize: 15; fg: Headset.connected ? Theme.blue : Theme.fg4
                    onClicked: Quickshell.execDetached([Config.bin("rice-launch"), "Bluetooth", "blueman-manager"])
                    onRightClicked: Shell.toggle("settings") }
                AudioWidget {}
                BatteryWidget {}
            }
            Sep { visible: root.open }
            IconButton { visible: root.open; icon: Icons.cog; size: 26; iconSize: 15; fg: Theme.accent; onClicked: Quickshell.execDetached([Config.bin("rice-launch"), "System Settings", "cinnamon-settings"]) }
            IconButton { visible: root.open; icon: Icons.tune; size: 26; iconSize: 15; fg: Theme.accent; onClicked: Shell.toggle("settings") }
            IconButton { visible: root.open; icon: Icons.power; size: 26; iconSize: 15; fg: Theme.accent; onClicked: Shell.toggle("power") }
        }
    }
}
