import QtQuick
import Quickshell
import qs
import qs.common
import qs.services

// Super+W: wallpapers as a row of cards, the current one large in the middle.
// Left/Right, mouse wheel or click to move, Enter (or click on the middle one) sets it, Esc closes.
Overlay {
    id: car
    name: "carousel"
    property bool placed: false
    onOverlayOpened: { placed = false; view.forceActiveFocus(); Wallpapers.load(); }
    onOverlayClosed: { closing.stop(); Wallpapers.release(); }

    function place() {        // start at the wallpaper that is in use
        if (placed || !Wallpapers.list.length) return;
        const i = Wallpapers.list.findIndex(w => w.path === Config.wallpaper);
        if (i < 0 && Wallpapers.loading) return;     // first scan: not there yet
        view.currentIndex = Math.max(0, i);
        view.positionViewAtIndex(view.currentIndex, ListView.Center);
        placed = true;
    }
    function move(d) { const n = Wallpapers.list.length; if (n) { placed = true; view.currentIndex = Math.max(0, Math.min(n - 1, view.currentIndex + d)); } }
    function pick() {
        const w = Wallpapers.list[view.currentIndex];
        if (!w || closing.running) return;
        Shell.style("wallpaper", w.path);
        closing.start();
    }
    Timer { id: closing; interval: 900; onTriggered: Shell.close() }
    Connections { target: Wallpapers; function onListChanged() { if (car.shown) car.place(); } function onLoadingChanged() { if (car.shown) car.place(); } }

    ListView {
        id: view
        readonly property real cardH: Math.round(parent.height * 0.36)
        readonly property real cardW: Math.round(cardH * 1.6)
        readonly property real slot: Math.round(cardW * 0.62)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: cardH + 40
        orientation: ListView.Horizontal
        model: Wallpapers.list
        cacheBuffer: 0
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - slot) / 2
        preferredHighlightEnd: (width + slot) / 2
        highlightMoveDuration: 220
        focus: true
        Keys.onPressed: e => {
            e.accepted = true;
            if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) car.move(-1);
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) car.move(1);
            else if (e.key === Qt.Key_PageUp) car.move(-5);
            else if (e.key === Qt.Key_PageDown) car.move(5);
            else if (e.key === Qt.Key_Home) car.move(-9999);
            else if (e.key === Qt.Key_End) car.move(9999);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) car.pick();
            else if (e.key === Qt.Key_Escape) Shell.close();
            else e.accepted = false;
        }
        delegate: Item {
            id: d
            required property var modelData
            required property int index
            readonly property bool cur: ListView.isCurrentItem
            width: view.slot
            height: view.height
            z: 100 - Math.abs(index - view.currentIndex)
            Rectangle {
                anchors.centerIn: parent
                width: view.cardW
                height: view.cardH
                scale: d.cur ? 1 : Math.max(0.45, 0.72 - 0.07 * (Math.abs(d.index - view.currentIndex) - 1))
                opacity: d.cur ? 1 : 0.8
                radius: Theme.radius
                color: Theme.bg1
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Image {
                    anchors.fill: parent
                    anchors.margins: 3
                    source: "file://" + d.modelData.thumb
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    radius: parent.radius
                    border.width: 3
                    border.color: d.cur ? Theme.accent : Theme.bg3
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (d.cur) car.pick(); else { car.placed = true; view.currentIndex = d.index; } } }
            }
        }
        WheelHandler {
            orientation: Qt.Vertical | Qt.Horizontal
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property real sum: 0
            onWheel: e => {
                sum += Math.abs(e.angleDelta.y) >= Math.abs(e.angleDelta.x) ? e.angleDelta.y : e.angleDelta.x;
                if (Math.abs(sum) >= 120) { car.move(sum < 0 ? 1 : -1); sum = 0; }
            }
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: view.bottom
        anchors.topMargin: 18
        width: label.implicitWidth + 32
        height: 34
        radius: Theme.radius
        color: Theme.surfaceHi
        border.width: 1
        border.color: Theme.border
        Txt {
            id: label
            anchors.centerIn: parent
            text: {
                const w = Wallpapers.list[view.currentIndex];
                return w ? w.name + "   ·   " + (view.currentIndex + 1) + " / " + Wallpapers.list.length : Wallpapers.loading ? "Reading wallpapers…" : "No wallpapers found";
            }
        }
    }
}
