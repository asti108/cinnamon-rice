import QtQuick
import Quickshell
import qs.services

// Creates an overlay when it is opened and frees it (and its full-screen buffers) shortly after it closes.
Scope {
    id: od
    required property string name
    default property alias overlay: loader.component
    readonly property bool wanted: Shell.overlay === name
    onWantedChanged: { if (wanted) { linger.stop(); loader.active = true; } else linger.restart(); }
    LazyLoader { id: loader }
    Timer { id: linger; interval: 8000; onTriggered: loader.active = false }
}
