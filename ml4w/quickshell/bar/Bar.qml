import QtQuick
import Quickshell
import qs
import qs.services

PanelWindow {
    id: bar
    visible: Shell.barVisible
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight + (Config.barMode === "fullwidth" ? 0 : Theme.barMargin)
    color: "transparent"
    // The space reserved for the bar is registered with the width of that moment (1 pixel while it
    // starts) and not updated with it, so windows could slide under the bar: register it again.
    property int nudge: 0
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: implicitHeight + nudge
    onWidthChanged: again.restart()
    onVisibleChanged: if (visible) again.restart()
    Timer { id: again; interval: 300; onTriggered: { bar.nudge = 1; back.start(); } }
    Timer { id: back; interval: 100; onTriggered: bar.nudge = 0 }
    BarIsland { anchors.fill: parent; barWindow: bar }
}
