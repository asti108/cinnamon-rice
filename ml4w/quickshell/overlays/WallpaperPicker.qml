import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.common
import qs.services

// Super+Ctrl+W: wallpapers in a sidebar on the left. Arrows + Enter or click; typing filters.
// The panel stays open, so several can be tried; the colours follow.
Overlay {
    id: wp
    name: "wallpaper"
    dim: false
    readonly property var all: Wallpapers.list
    readonly property string q: search.text.trim().toLowerCase()
    readonly property var shownList: q ? all.filter(w => w.name.toLowerCase().indexOf(q) >= 0) : all

    onOverlayOpened: { search.text = ""; search.input.forceActiveFocus(); Wallpapers.load(); }
    onOverlayClosed: Wallpapers.release()

    function pick(i) { const w = shownList[i]; if (w) Shell.style("wallpaper", w.path); }
    function move(d) { grid.currentIndex = Math.max(0, Math.min(shownList.length - 1, grid.currentIndex + d)); }

    Card {
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Theme.barMargin + 2 }
        width: 330
        color: Theme.surfaceHi
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Field {
                    id: search
                    Layout.fillWidth: true
                    icon: Icons.image
                    placeholder: "Search wallpapers"
                    onAccepted: wp.pick(grid.currentIndex)
                    input.onTextChanged: grid.currentIndex = 0
                    input.Keys.onPressed: e => {
                        const step = ({ [Qt.Key_Down]: 2, [Qt.Key_Up]: -2, [Qt.Key_Tab]: 1, [Qt.Key_Backtab]: -1 })[e.key];
                        if (step) { wp.move(step); e.accepted = true; }
                        else if (!search.text && (e.key === Qt.Key_Left || e.key === Qt.Key_Right)) { wp.move(e.key === Qt.Key_Right ? 1 : -1); e.accepted = true; }
                        else if (e.key === Qt.Key_Escape) { Shell.close(); e.accepted = true; }
                    }
                }
                IconButton { icon: Icons.dice; size: 32; fg: Theme.accent; onClicked: Shell.style("random") }
                IconButton { icon: Icons.close; size: 32; onClicked: Shell.close() }
            }
            Toggle {
                Layout.fillWidth: true
                label: "Colours from wallpaper"
                on: Config.fromWallpaper
                onToggled: Shell.style("colors", Config.fromWallpaper ? "off" : "on")
            }
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.floor(width / 2)
                cellHeight: 106
                model: wp.shownList
                boundsBehavior: Flickable.StopAtBounds
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
                delegate: Item {
                    id: d
                    required property var modelData
                    required property int index
                    readonly property bool used: modelData.path === Config.wallpaper
                    width: grid.cellWidth
                    height: grid.cellHeight
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        color: Theme.bg1
                        radius: 6
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: "file://" + d.modelData.thumb
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 20
                            color: Qt.rgba(0, 0, 0, 0.6)
                            Txt { anchors.fill: parent; anchors.margins: 4; text: d.modelData.name; color: "#ffffff"; font.pixelSize: 10; horizontalAlignment: Text.AlignHCenter }
                        }
                        Rectangle {
                            visible: d.used
                            anchors { right: parent.right; top: parent.top; margins: 5 }
                            width: 20; height: 20; radius: 10
                            color: Theme.accent
                            Glyph { anchors.centerIn: parent; text: Icons.check; size: 13; color: Theme.bg0h }
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 7
                        color: "transparent"
                        border.width: d.index === grid.currentIndex ? 3 : 1
                        border.color: d.index === grid.currentIndex || h.hovered ? Theme.accent : Theme.border
                    }
                    HoverHandler { id: h }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { grid.currentIndex = d.index; wp.pick(d.index); } }
                }
            }
            Txt {
                Layout.fillWidth: true
                text: wp.shownList.length ? "Arrows · Enter set · Esc close" : Wallpapers.loading ? "Reading wallpapers…" : "Nothing found"
                color: Theme.fg4
                font.pixelSize: Theme.fontSmall
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
