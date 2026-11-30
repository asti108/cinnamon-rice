import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.common
import qs.services

PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight + Theme.barMargin
    color: "transparent"

    component Island: Rectangle {
        color: Theme.surface
        radius: Theme.radius
        border.color: Theme.border
        border.width: 1
        height: Theme.barHeight
        anchors.top: parent.top
        anchors.topMargin: Theme.barMargin
    }

    // ---------------------------------------------------------------- left
    Island {
        id: left
        anchors.left: parent.left
        anchors.leftMargin: Theme.barMargin
        width: leftRow.implicitWidth + 16
        RowLayout {
            id: leftRow
            anchors.centerIn: parent
            spacing: 8
            IconButton {
                icon: Icons.apps
                size: 26
                iconSize: 15
                fg: Theme.accent
                onClicked: Shell.toggle("launcher")
            }
            Workspaces {}
            LayoutIndicator {}
            Txt {
                Layout.maximumWidth: Math.max(80, Math.min(380, bar.width / 2 - 340))
                Layout.preferredWidth: Math.min(implicitWidth, Layout.maximumWidth)
                visible: text !== ""
                text: Wm.title
                color: Theme.fg3
                font.pixelSize: Theme.fontSmall + 1
                Private {}
            }
        }
    }

    // ---------------------------------------------------------------- center
    Island {
        anchors.horizontalCenter: parent.horizontalCenter
        width: clock.implicitWidth + 24
        Clock { id: clock; anchors.centerIn: parent }
    }

    // ---------------------------------------------------------------- right
    Island {
        anchors.right: parent.right
        anchors.rightMargin: Theme.barMargin
        width: rightRow.implicitWidth + 18
        RowLayout {
            id: rightRow
            anchors.centerIn: parent
            spacing: 10
            MediaMini { Layout.maximumWidth: 260 }
            Tray { barWindow: bar }
            AudioWidget {}
            NetWidget {}
            BatteryWidget {}
            IconButton {
                icon: Icons.power
                size: 26
                iconSize: 15
                fg: Theme.red
                onClicked: Shell.toggle("power")
            }
        }
    }
}
