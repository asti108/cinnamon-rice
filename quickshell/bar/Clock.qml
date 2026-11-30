import QtQuick
import Quickshell
import qs
import qs.common
import qs.services

Item {
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    SystemClock { id: sc; precision: SystemClock.Minutes }
    Row {
        id: row
        spacing: 8
        Txt {
            text: Qt.formatDateTime(sc.date, Config.use24h ? "HH:mm" : "h:mm AP")
            color: Theme.fg0
            font.bold: true
        }
        Txt {
            text: Qt.formatDateTime(sc.date, "ddd d MMM")
            color: Theme.fg4
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: { Shell.dashboardFocus = "notes"; Shell.toggle("dashboard"); }
    }
}
