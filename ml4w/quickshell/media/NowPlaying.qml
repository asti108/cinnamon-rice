import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Services.Mpris
import qs
import qs.common
import qs.services
import "Util.js" as U

// MPRIS controller for whatever app is playing (Firefox/YouTube, Feishin, Spotify, mpv...).
Item {
    id: np
    property bool large: false
    readonly property MprisPlayer p: Media.active
    readonly property real len: p && p.lengthSupported ? p.length : 0
    readonly property real pos: p && p.positionSupported ? p.position : 0

    Timer {
        running: np.visible && !!np.p && np.p.isPlaying
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: np.p.positionChanged()
    }

    // soft background from the cover
    Image {
        id: bgArt
        anchors.fill: parent
        source: np.p ? np.p.trackArtUrl : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: 96
        sourceSize.height: 96
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: bgArt
        visible: bgArt.status === Image.Ready
        blurEnabled: true
        blur: 1.0
        blurMax: 48
        saturation: -0.2
        opacity: 0.28
    }

    Column {
        anchors.centerIn: parent
        visible: !np.p
        spacing: 8
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; text: Icons.headphones; size: 34; color: Theme.bg3 }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Nothing is playing"; color: Theme.fg4 }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Start music or a video in any app"; color: Theme.bg4; font.pixelSize: Theme.fontSmall }
    }

    GridLayout {
        anchors.fill: parent
        anchors.margins: 12
        visible: !!np.p
        columns: np.large ? 1 : 2
        columnSpacing: 14
        rowSpacing: 12

        CoverArt {
            Layout.preferredWidth: np.large ? Math.min(parent.width, 260) : 112
            Layout.preferredHeight: Layout.preferredWidth
            Layout.alignment: np.large ? Qt.AlignHCenter : Qt.AlignTop
            source: np.p ? np.p.trackArtUrl : ""
            fallback: Icons.music
            Private {}
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: !np.large
            spacing: 4
            Txt {
                Layout.fillWidth: true
                text: np.p ? (np.p.trackTitle || "Unknown title") : ""
                color: Theme.fg0
                font.pixelSize: np.large ? Theme.fontBig + 2 : Theme.fontBig - 1
                font.bold: true
                horizontalAlignment: np.large ? Text.AlignHCenter : Text.AlignLeft
                Private {}
            }
            Txt {
                Layout.fillWidth: true
                text: np.p ? [np.p.trackArtist, np.p.trackAlbum].filter(x => x).join(" · ") : ""
                color: Theme.fg3
                visible: text !== ""
                horizontalAlignment: np.large ? Text.AlignHCenter : Text.AlignLeft
                Private {}
            }
            Item { Layout.fillHeight: true; visible: !np.large }
            SeekBar {
                Layout.fillWidth: true
                visible: np.len > 0
                value: np.len > 0 ? np.pos / np.len : 0
                interactive: !!np.p && np.p.canSeek
                onSeek: f => { if (np.p && np.p.canSeek) np.p.position = f * np.len; }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: np.len > 0
                Txt { text: U.fmt(np.pos); color: Theme.fg4; font.pixelSize: Theme.fontSmall }
                Item { Layout.fillWidth: true }
                Txt { text: U.fmt(np.len); color: Theme.fg4; font.pixelSize: Theme.fontSmall }
            }
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6
                IconButton {
                    icon: np.p && np.p.shuffle ? Icons.shuffle : Icons.shuffleOff
                    size: 28
                    visible: !!np.p && np.p.shuffleSupported
                    active: !!np.p && np.p.shuffle
                    onClicked: np.p.shuffle = !np.p.shuffle
                }
                IconButton {
                    icon: Icons.prev
                    size: 32
                    enabledLook: !!np.p && np.p.canGoPrevious
                    onClicked: np.p.previous()
                }
                IconButton {
                    icon: np.p && np.p.isPlaying ? Icons.pause : Icons.play
                    size: 42
                    active: true
                    enabledLook: !!np.p && np.p.canTogglePlaying
                    onClicked: np.p.togglePlaying()
                }
                IconButton {
                    icon: Icons.next
                    size: 32
                    enabledLook: !!np.p && np.p.canGoNext
                    onClicked: np.p.next()
                }
                IconButton {
                    icon: !np.p ? Icons.repeatOff : np.p.loopState === MprisLoopState.Track ? Icons.repeatOne : np.p.loopState === MprisLoopState.Playlist ? Icons.repeat : Icons.repeatOff
                    size: 28
                    visible: !!np.p && np.p.loopSupported
                    active: !!np.p && np.p.loopState !== MprisLoopState.None
                    onClicked: np.p.loopState = np.p.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                        : np.p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: chip.implicitWidth + 16
                    radius: 11
                    color: Theme.bg1
                    Txt {
                        id: chip
                        anchors.centerIn: parent
                        text: (np.p ? np.p.identity : "") + (Media.players.length > 1 ? "  " + Icons.chevRight : "")
                        color: Theme.fg3
                        font.pixelSize: Theme.fontSmall
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Media.cycle()
                    }
                }
                Item { Layout.fillWidth: true }
                Glyph {
                    visible: !!np.p && np.p.volumeSupported
                    text: Icons.volMed
                    size: 14
                    color: Theme.fg4
                }
                SeekBar {
                    Layout.preferredWidth: np.large ? 140 : 80
                    visible: !!np.p && np.p.volumeSupported
                    value: np.p ? np.p.volume : 0
                    fill: Theme.blue
                    onSeek: f => np.p.volume = f
                }
                IconButton {
                    icon: Icons.openExt
                    size: 24
                    visible: !!np.p && np.p.canRaise
                    onClicked: { np.p.raise(); Shell.closeForLaunch(); }
                }
            }
        }
    }

    function key(e) {
        if (!np.p) return false;
        switch (e.key) {
        case Qt.Key_Space: case Qt.Key_K: if (np.p.canTogglePlaying) np.p.togglePlaying(); return true;
        case Qt.Key_Left: case Qt.Key_J: if (np.p.canSeek) np.p.position = Math.max(0, np.pos - 5); return true;
        case Qt.Key_Right: case Qt.Key_L: if (np.p.canSeek) np.p.position = Math.min(np.len, np.pos + 5); return true;
        case Qt.Key_Up: if (np.p.volumeSupported) np.p.volume = Math.min(1, np.p.volume + 0.05); else Audio.step(5); return true;
        case Qt.Key_Down: if (np.p.volumeSupported) np.p.volume = Math.max(0, np.p.volume - 0.05); else Audio.step(-5); return true;
        case Qt.Key_N: if (np.p.canGoNext) np.p.next(); return true;
        case Qt.Key_P: if (np.p.canGoPrevious) np.p.previous(); return true;
        case Qt.Key_C: Media.cycle(); return true;
        case Qt.Key_S: if (np.p.shuffleSupported) np.p.shuffle = !np.p.shuffle; return true;
        }
        return false;
    }
}
