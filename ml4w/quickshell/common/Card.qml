import QtQuick
import qs

Rectangle {
    property bool solid: false
    color: solid ? Theme.bg0 : Theme.surface
    radius: Theme.radius
    border.color: Theme.border
    border.width: 1
    // keep clicks on the card from reaching what is underneath (e.g. an overlay's scrim)
    MouseArea { anchors.fill: parent; z: -1; acceptedButtons: Qt.AllButtons }
}
