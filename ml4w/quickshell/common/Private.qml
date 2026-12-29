import QtQuick
import qs.services

// Put inside (or next to, with `target:`) anything that shows personal content:
// `rice-ml4w screenshot` blurs it. Invisible and takes no space, also inside layouts.
Item {
    id: m
    property Item target: parent
    property bool active: true
    readonly property bool windowShown: Window.window ? Window.window.visible : false
    readonly property real dpr: Screen.devicePixelRatio
    visible: false
    width: 0
    height: 0
    Component.onCompleted: Privacy.add(m)
    Component.onDestruction: Privacy.remove(m)
}
