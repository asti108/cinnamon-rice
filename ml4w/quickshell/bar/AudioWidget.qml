import QtQuick
import Quickshell
import qs
import qs.common
import qs.services

Item {
    visible: Audio.available
    implicitWidth: row.implicitWidth
    implicitHeight: 24
    Row {
        id: row
        spacing: 4
        anchors.verticalCenter: parent.verticalCenter
        Glyph {
            text: Audio.muted || Audio.volume === 0 ? Icons.volOff : Audio.volume < 34 ? Icons.volLow : Audio.volume < 67 ? Icons.volMed : Icons.volHigh
            size: 16
            color: Audio.muted ? Theme.bg4 : Theme.blue
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            text: Audio.volume + "%"
            color: Audio.muted ? Theme.bg4 : Theme.fg2
            font.pixelSize: Theme.fontSmall + 1
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            if (m.button === Qt.RightButton) Quickshell.execDetached(["cinnamon-settings", "sound"]);
            else Audio.toggleMute();
        }
        onWheel: w => Audio.step(w.angleDelta.y > 0 ? 5 : -5)
    }
}
