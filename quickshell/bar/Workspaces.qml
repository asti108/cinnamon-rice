import QtQuick
import qs
import qs.common
import qs.services

Row {
    spacing: 4
    Repeater {
        model: Wm.count
        delegate: Rectangle {
            id: ws
            required property int index
            readonly property bool current: index === Wm.current
            readonly property bool occupied: Wm.isOccupied(index)
            readonly property bool urgent: Wm.isUrgent(index)
            anchors.verticalCenter: parent.verticalCenter
            width: current ? 26 : (occupied ? 20 : 8)
            height: current || occupied ? 20 : 8
            radius: height / 2
            color: urgent ? Theme.red : current ? Theme.accent : occupied ? Theme.bg2 : Theme.bg3
            Behavior on width { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
            Txt {
                anchors.centerIn: parent
                visible: ws.current || ws.occupied
                text: String(ws.index + 1)
                color: ws.current ? Theme.bg0 : Theme.fg
                font.pixelSize: Theme.fontSmall
                font.bold: ws.current
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -3
                cursorShape: Qt.PointingHandCursor
                onClicked: Wm.command("workspace " + (ws.index + 1))
            }
        }
    }
    WheelHandler {
        onWheel: e => {
            const n = Wm.count;
            const next = (Wm.current + (e.angleDelta.y < 0 ? 1 : -1) + n) % n;
            Wm.command("workspace " + (next + 1));
        }
    }
}
