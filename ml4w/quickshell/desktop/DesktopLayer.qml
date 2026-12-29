import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.common
import qs.services
import qs.media
import qs.notes

// Widgets that live on the desktop itself, underneath all windows
// (visible on empty workspaces or with Super+D). Click into them to type.
PanelWindow {
    id: layer
    screen: Quickshell.screens[0]
    visible: Config.desktopWidgets && Shell.desktopVisible
    anchors { top: true; right: true; bottom: true }
    // stay inside the work area (below our bar, above a visible Cinnamon panel)
    readonly property var wa: Wm.workarea
    readonly property int sw: screen ? screen.width : 1920
    readonly property int sh: screen ? screen.height : 1080
    margins {
        top: Math.max(Theme.barHeight + Theme.barMargin, wa.length === 4 ? wa[1] : 0) + Theme.gap * 2
        right: Math.max(0, wa.length === 4 ? sw - (wa[0] + wa[2]) : 0) + Theme.gap * 2
        bottom: Math.max(0, wa.length === 4 ? sh - (wa[1] + wa[3]) : 0) + Theme.gap * 2
    }
    implicitWidth: Math.min(470, Math.round((screen ? screen.width : 1920) * 0.27))
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: false
    focusable: true
    color: "transparent"

    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.gap + 4

        // big clock
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 104
            SystemClock { id: sc; precision: SystemClock.Minutes }
            Column {
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                Txt {
                    anchors.right: parent.right
                    text: Qt.formatDateTime(sc.date, Config.use24h ? "HH:mm" : "h:mm AP")
                    font.pixelSize: 64
                    font.bold: true
                    // on the bare wallpaper: stays light in the ml4w light mode too
                    color: Theme.light ? "#ffffff" : Theme.fg0
                    style: Text.Raised
                    styleColor: "#80000000"
                }
                Txt {
                    anchors.right: parent.right
                    text: Qt.formatDateTime(sc.date, "dddd, d MMMM")
                    font.pixelSize: Theme.fontBig
                    color: Theme.light ? "#f2f2f2" : Theme.fg2
                    style: Text.Raised
                    styleColor: "#80000000"
                }
            }
        }

        MediaCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 300
            prio: 1
            live: layer.visible
        }

        NotesCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
