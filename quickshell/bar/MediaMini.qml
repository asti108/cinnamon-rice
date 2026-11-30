import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs
import qs.common
import qs.services

// Now playing in the bar. Click: play/pause, scroll: next/previous, right click: dashboard.
Item {
    id: mm
    readonly property bool local: Media.localActive && Player.hasMedia
    readonly property var mp: Media.active
    readonly property string title: local ? Player.trackTitle : (mp ? (mp.trackTitle || mp.identity) : "")
    readonly property string artist: local ? Player.trackArtist : (mp ? mp.trackArtist : "")
    readonly property bool playing: local ? Player.playing : (mp ? mp.isPlaying : false)

    visible: title !== ""
    implicitWidth: row.implicitWidth
    implicitHeight: 24

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 6
        Glyph {
            text: mm.playing ? Icons.pause : Icons.play
            size: 15
            color: Theme.accent
        }
        Txt {
            Layout.fillWidth: true
            Layout.maximumWidth: 220
            text: mm.artist ? mm.title + " · " + mm.artist : mm.title
            color: Theme.fg2
            font.pixelSize: Theme.fontSmall + 1
            Private {}
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            if (m.button === Qt.RightButton) { Shell.dashboardFocus = "media"; Shell.open("dashboard"); }
            else if (m.button === Qt.MiddleButton) Media.cycle();
            else Media.playPause();
        }
        onWheel: w => { if (w.angleDelta.y < 0) Media.next(); else Media.previous(); }
    }
}
