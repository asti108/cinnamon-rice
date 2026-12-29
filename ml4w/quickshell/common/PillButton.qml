import QtQuick
import qs

// Outlined text button; `active` fills it.
Rectangle {
    id: p
    property string text: ""
    property bool active: false
    signal clicked()

    implicitWidth: label.implicitWidth + 22
    implicitHeight: 28
    radius: Theme.radiusSmall
    opacity: enabled ? 1 : 0.45
    color: active ? Theme.accent : hover.hovered ? Theme.bg2 : "transparent"
    border.width: 1
    border.color: active ? Theme.accent : Theme.border
    HoverHandler { id: hover }
    Txt { id: label; anchors.centerIn: parent; text: p.text; color: p.active ? Theme.bg0h : Theme.fg; font.pixelSize: Theme.fontSmall + 1 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: p.clicked() }
}
