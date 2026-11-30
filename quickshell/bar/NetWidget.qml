import QtQuick
import Quickshell
import qs
import qs.common
import qs.services

Item {
    visible: Net.available
    implicitWidth: g.implicitWidth
    implicitHeight: 24
    Glyph {
        id: g
        anchors.centerIn: parent
        size: 16
        text: Net.kind === "ethernet" ? Icons.ethernet
            : Net.kind === "wifi" ? (Net.signal > 75 ? Icons.wifi4 : Net.signal > 50 ? Icons.wifi3 : Net.signal > 25 ? Icons.wifi2 : Icons.wifi1)
            : Icons.wifiOff
        color: Net.kind === "none" ? Theme.red : Theme.aqua
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: Quickshell.execDetached(["cinnamon-settings", "network"])
    }
}
