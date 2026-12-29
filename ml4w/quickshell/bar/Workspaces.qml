import QtQuick
import qs
import qs.common
import qs.services

// Outlined circles: 1-5 always, higher ones while they are in use. The current one is filled.
Row {
    spacing: 5
    Repeater {
        model: Wm.count
        delegate: Rectangle {
            id: ws
            required property int index
            readonly property bool current: index === Wm.current
            readonly property bool occupied: Wm.isOccupied(index)
            visible: index < 5 || current || occupied
            anchors.verticalCenter: parent.verticalCenter
            width: 20; height: 20; radius: 10
            color: current ? Theme.accent : hover.hovered ? Theme.bg2 : "transparent"
            border.width: 1
            border.color: Wm.isUrgent(index) ? Theme.red : current || occupied ? Theme.accent : Theme.bg3
            Behavior on color { ColorAnimation { duration: Theme.anim } }
            HoverHandler { id: hover }
            Txt {
                anchors.centerIn: parent
                text: ws.index + 1
                color: ws.current ? Theme.selText : ws.occupied ? Theme.accent : Theme.bg4
                font.pixelSize: Theme.fontSmall
                font.bold: ws.current
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -2
                cursorShape: Qt.PointingHandCursor
                onClicked: Wm.command("workspace " + (ws.index + 1))
            }
        }
    }
    WheelHandler {
        onWheel: e => {
            const n = Wm.count;
            Wm.command("workspace " + ((Wm.current + (e.angleDelta.y < 0 ? 1 : -1) + n) % n + 1));
        }
    }
}
