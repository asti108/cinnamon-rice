import QtQuick
import qs

// Label with an on/off switch.
Item {
    id: t
    property string label: ""
    property bool on: false
    signal toggled()

    implicitHeight: 28
    implicitWidth: txt.implicitWidth + 60
    opacity: enabled ? 1 : 0.45
    Txt { id: txt; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: t.label }
    Rectangle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 38; height: 20; radius: 10
        color: t.on ? Theme.accent : "transparent"
        border.width: 1
        border.color: t.on ? Theme.accent : Theme.bg4
        Rectangle {
            x: t.on ? parent.width - width - 3 : 3
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14; radius: 7
            color: t.on ? Theme.bg0h : Theme.bg4
            Behavior on x { NumberAnimation { duration: Theme.anim } }
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.toggled() }
}
