import QtQuick
import qs

// Round icon button. `active` highlights it (e.g. shuffle on).
Rectangle {
    id: b
    property string icon: ""
    property int size: 30
    property int iconSize: Math.round(size * 0.55)
    property bool active: false
    property bool enabledLook: true
    property color fg: active ? Theme.bg0 : (enabledLook ? Theme.fg : Theme.bg4)
    property color bg: active ? Theme.accent : (mouse.containsMouse && enabledLook ? Theme.bg2 : "transparent")
    property string tip: ""
    signal clicked()
    signal rightClicked()

    width: size
    height: size
    radius: size / 2
    color: bg
    Behavior on color { ColorAnimation { duration: Theme.anim } }

    Glyph {
        anchors.centerIn: parent
        text: b.icon
        size: b.iconSize
        color: b.fg
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => { if (m.button === Qt.RightButton) b.rightClicked(); else if (b.enabledLook) b.clicked(); }
    }
}
