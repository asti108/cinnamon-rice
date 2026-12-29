import QtQuick
import QtQuick.Layouts
import QtMultimedia
import qs
import qs.common
import qs.services
import "../media/Util.js" as U

// Fullscreen view for the built-in player (F or double-click on the video).
Overlay {
    id: vf
    name: "video"
    dim: false
    property bool chrome: true

    onOverlayOpened: { chrome = true; hideTimer.restart(); area.forceActiveFocus(); }
    onShownChanged: { if (shown) Player.registerOutput(vo, 3); else Player.unregisterOutput(vo); }

    Rectangle { anchors.fill: parent; color: "black" }
    VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectFit; Private {} }

    Timer { id: hideTimer; interval: 2500; onTriggered: vf.chrome = false }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        focus: true
        cursorShape: vf.chrome ? Qt.ArrowCursor : Qt.BlankCursor
        onPositionChanged: { vf.chrome = true; hideTimer.restart(); }
        onClicked: Player.toggle()
        onDoubleClicked: Shell.close()
        Keys.onPressed: e => {
            vf.chrome = true; hideTimer.restart();
            switch (e.key) {
            case Qt.Key_Escape: case Qt.Key_F: case Qt.Key_Q: Shell.close(); break;
            case Qt.Key_Space: case Qt.Key_K: Player.toggle(); break;
            case Qt.Key_Left: case Qt.Key_J: Player.seekBy(e.modifiers & Qt.ShiftModifier ? -30 : -5); break;
            case Qt.Key_Right: case Qt.Key_L: Player.seekBy(e.modifiers & Qt.ShiftModifier ? 30 : 5); break;
            case Qt.Key_Up: Player.setVolume(Player.volume + 0.05); break;
            case Qt.Key_Down: Player.setVolume(Player.volume - 0.05); break;
            case Qt.Key_N: Player.next(); break;
            case Qt.Key_P: Player.prev(); break;
            case Qt.Key_M: Player.muted = !Player.muted; break;
            default: return;
            }
            e.accepted = true;
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 96
        opacity: vf.chrome ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: "#cc000000" }
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            anchors.topMargin: 30
            RowLayout {
                Txt { text: Player.trackTitle; color: Theme.fg0; font.bold: true; Layout.fillWidth: true }
                Txt { text: U.fmt(Player.position) + " / " + U.fmt(Player.duration); color: Theme.fg3 }
            }
            SeekBar {
                Layout.fillWidth: true
                value: Player.duration > 0 ? Player.position / Player.duration : 0
                interactive: Player.mediaPlayer.seekable
                onSeek: f => Player.seekTo(f * Player.duration)
            }
        }
    }
}
