import QtQuick
import QtQuick.Layouts
import QtMultimedia
import qs
import qs.common
import qs.services
import "Util.js" as U

// Built-in player UI. Several instances can exist (desktop, dashboard, fullscreen);
// the one with the highest `prio` that is `live` receives the video frames.
Item {
    id: lp
    property bool large: false
    property int prio: 1
    property bool live: true
    property bool showPlaylist: large
    property bool urlMode: false

    function register() { if (lp.live) Player.registerOutput(vo, lp.prio); else Player.unregisterOutput(vo); }
    onLiveChanged: register()
    Component.onCompleted: register()
    Component.onDestruction: Player.unregisterOutput(vo)

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // ---------------------------------------------------------- screen
            Rectangle {
                id: screen
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 90
                radius: Theme.radiusSmall
                color: Theme.bg0h
                clip: true
                Private { active: Player.hasVideo }
                VideoOutput {
                    id: vo
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectFit
                    visible: Player.hasVideo && Player.isOutput(vo)
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    visible: !vo.visible
                    width: parent.width - 24
                    Glyph {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Player.hasMedia ? (Player.hasVideo ? Icons.tvPlay : Icons.music) : Icons.folderMusic
                        size: Math.min(48, screen.height * 0.4)
                        color: Player.playing ? Theme.accent : Theme.bg3
                    }
                    Txt {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: Player.hasMedia ? (Player.hasVideo ? "Video is shown in another view" : "") : "Open a file, a folder or a link"
                        color: Theme.fg4
                        font.pixelSize: Theme.fontSmall
                        visible: text !== ""
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onDoubleClicked: if (Player.hasVideo) Shell.open("video")
                    onClicked: Player.toggle()
                }
                Txt {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 6
                    visible: Player.status !== ""
                    text: Player.status
                    color: Theme.orange
                    font.pixelSize: Theme.fontSmall
                    width: parent.width - 12
                    Private {}
                }
            }

            // ---------------------------------------------------------- title
            Txt {
                Layout.fillWidth: true
                text: Player.hasMedia ? Player.trackTitle : "Built-in player"
                color: Theme.fg0
                font.bold: true
                font.pixelSize: lp.large ? Theme.fontBig : Theme.fontSize
                Private { active: Player.hasMedia }
            }
            Txt {
                Layout.fillWidth: true
                visible: text !== ""
                text: Player.trackArtist
                color: Theme.fg3
                font.pixelSize: Theme.fontSmall
                Private {}
            }

            // ---------------------------------------------------------- seek
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: Player.hasMedia
                Txt { text: U.fmt(Player.position); color: Theme.fg4; font.pixelSize: Theme.fontSmall }
                SeekBar {
                    Layout.fillWidth: true
                    value: Player.duration > 0 ? Player.position / Player.duration : 0
                    interactive: Player.mediaPlayer.seekable
                    onSeek: f => Player.seekTo(f * Player.duration)
                }
                Txt { text: U.fmt(Player.duration); color: Theme.fg4; font.pixelSize: Theme.fontSmall }
            }

            // ---------------------------------------------------------- url input
            Field {
                id: urlField
                Layout.fillWidth: true
                visible: lp.urlMode
                icon: Icons.link
                placeholder: Player.ytdlp ? "Media URL or YouTube link, Enter to play" : "Media URL (http, rtsp...), Enter to play"
                Private { active: urlField.text !== "" }
                onAccepted: { Player.openUrl(text); text = ""; lp.urlMode = false; }
                input.Keys.onEscapePressed: { lp.urlMode = false; lp.forceActiveFocus(); }
            }

            // ---------------------------------------------------------- controls
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                IconButton { icon: Icons.folder; size: 28; tip: "Open files"; onClicked: Player.openFiles() }
                IconButton { icon: Icons.folderMusic; size: 28; tip: "Play folder"; onClicked: Player.openFolder() }
                IconButton {
                    icon: Icons.link; size: 28; active: lp.urlMode; tip: "Open link"
                    onClicked: { lp.urlMode = !lp.urlMode; if (lp.urlMode) urlField.input.forceActiveFocus(); }
                }
                Item { Layout.fillWidth: true }
                IconButton { icon: Icons.prev; size: 30; enabledLook: Player.hasMedia; onClicked: Player.prev() }
                IconButton {
                    icon: Player.playing ? Icons.pause : Icons.play
                    size: 38
                    active: true
                    enabledLook: Player.playlist.length > 0
                    onClicked: Player.toggle()
                }
                IconButton { icon: Icons.next; size: 30; enabledLook: Player.playlist.length > 1 || Player.repeatMode === 1; onClicked: Player.next() }
                Item { Layout.fillWidth: true }
                IconButton { icon: Player.shuffle ? Icons.shuffle : Icons.shuffleOff; size: 26; active: Player.shuffle; onClicked: Player.toggleShuffle() }
                IconButton {
                    icon: Player.repeatMode === 2 ? Icons.repeatOne : Player.repeatMode === 1 ? Icons.repeat : Icons.repeatOff
                    size: 26
                    active: Player.repeatMode !== 0
                    onClicked: Player.cycleRepeat()
                }
                IconButton { icon: Icons.fullscreen; size: 26; visible: Player.hasVideo; onClicked: Shell.open("video") }
                IconButton { icon: Icons.playlist; size: 26; active: lp.showPlaylist; visible: lp.large; onClicked: lp.showPlaylist = !lp.showPlaylist }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Glyph { text: Player.muted ? Icons.volOff : Icons.volMed; size: 14; color: Theme.fg4
                    MouseArea { anchors.fill: parent; onClicked: Player.muted = !Player.muted } }
                SeekBar { Layout.fillWidth: true; value: Player.volume; fill: Theme.blue; onSeek: f => Player.setVolume(f) }
                Txt { text: Math.round(Player.volume * 100) + "%"; color: Theme.fg4; font.pixelSize: Theme.fontSmall }
            }
        }

        // ---------------------------------------------------------- playlist
        Rectangle {
            Layout.preferredWidth: 260
            Layout.fillHeight: true
            visible: lp.showPlaylist
            radius: Theme.radiusSmall
            color: Theme.bg0h
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Txt { text: "Queue · " + Player.playlist.length; color: Theme.fg3; font.pixelSize: Theme.fontSmall; Layout.fillWidth: true }
                    IconButton { icon: Icons.trash; size: 22; visible: Player.playlist.length > 0; onClicked: Player.clear() }
                }
                ListView {
                    id: queue
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: Player.playlist
                    currentIndex: Player.index
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        width: queue.width
                        height: 26
                        radius: 6
                        color: index === Player.index ? Theme.bg2 : (hov.hovered ? Theme.bg1 : "transparent")
                        HoverHandler { id: hov }
                        Txt {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.right: rm.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: (row.index === Player.index && Player.playing ? Icons.play + " " : "") + row.modelData.title
                            color: row.index === Player.index ? Theme.accent : Theme.fg2
                            font.pixelSize: Theme.fontSmall
                            Private {}
                        }
                        MouseArea { anchors.fill: parent; onClicked: Player.playIndex(row.index) }
                        IconButton { id: rm; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; icon: Icons.close; size: 20; visible: hov.hovered; onClicked: Player.removeAt(row.index) }
                    }
                    Txt {
                        anchors.centerIn: parent
                        visible: Player.playlist.length === 0
                        text: "Empty"
                        color: Theme.bg4
                    }
                }
            }
        }
    }

    function key(e) {
        if (lp.urlMode) return false;
        switch (e.key) {
        case Qt.Key_Space: case Qt.Key_K: Player.toggle(); return true;
        case Qt.Key_Left: case Qt.Key_J: Player.seekBy(e.modifiers & Qt.ShiftModifier ? -30 : -5); return true;
        case Qt.Key_Right: case Qt.Key_L: Player.seekBy(e.modifiers & Qt.ShiftModifier ? 30 : 5); return true;
        case Qt.Key_Up: Player.setVolume(Player.volume + 0.05); return true;
        case Qt.Key_Down: Player.setVolume(Player.volume - 0.05); return true;
        case Qt.Key_N: Player.next(); return true;
        case Qt.Key_P: Player.prev(); return true;
        case Qt.Key_M: Player.muted = !Player.muted; return true;
        case Qt.Key_S: Player.toggleShuffle(); return true;
        case Qt.Key_R: Player.cycleRepeat(); return true;
        case Qt.Key_O: Player.openFiles(); return true;
        case Qt.Key_D: Player.openFolder(); return true;
        case Qt.Key_U: lp.urlMode = true; urlField.input.forceActiveFocus(); return true;
        case Qt.Key_F: if (Player.hasVideo) Shell.open("video"); return true;
        }
        return false;
    }
}
