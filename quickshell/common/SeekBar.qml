import QtQuick
import qs

// Horizontal progress/seek bar. Emits seek(fraction) on click or drag release.
Item {
    id: s
    property real value: 0          // 0..1
    property bool interactive: true
    property color fill: Theme.accent
    property color track: Theme.bg2
    property int thickness: 4
    signal seek(real fraction)

    implicitHeight: 16
    readonly property real shown: drag.pressed ? drag.frac : Math.max(0, Math.min(1, value))

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: s.thickness
        radius: height / 2
        color: s.track
        Rectangle {
            width: parent.width * s.shown
            height: parent.height
            radius: height / 2
            color: s.fill
        }
    }
    Rectangle {
        visible: s.interactive && (drag.containsMouse || drag.pressed)
        x: s.width * s.shown - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 12; height: 12; radius: 6
        color: Theme.fg
    }
    MouseArea {
        id: drag
        property real frac: 0
        anchors.fill: parent
        enabled: s.interactive
        hoverEnabled: true
        cursorShape: s.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: m => frac = Math.max(0, Math.min(1, m.x / width))
        onPositionChanged: m => { if (pressed) frac = Math.max(0, Math.min(1, m.x / width)); }
        onReleased: s.seek(frac)
        onWheel: w => s.seek(Math.max(0, Math.min(1, s.value + (w.angleDelta.y > 0 ? 0.02 : -0.02))))
    }
}
