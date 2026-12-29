import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs
import qs.common
import qs.services

Row {
    id: tray
    required property var barWindow
    spacing: 6
    function sniHidden(i): bool { return Config.trayHidden([i.id, i.title, i.icon]); }
    function xappHidden(i): bool { return Config.trayHidden([i.id, i.name, i.icon]); }
    visible: SystemTray.items.values.some(i => !sniHidden(i)) || XappTray.items.some(i => !xappHidden(i))

    Repeater {
        model: SystemTray.items
        delegate: Item {
            id: it
            required property SystemTrayItem modelData
            visible: !tray.sniHidden(modelData)
            width: 18
            height: 18
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            IconImage {
                anchors.fill: parent
                source: it.modelData.icon
                asynchronous: true
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => {
                    const item = it.modelData;
                    if (m.button === Qt.MiddleButton) { item.secondaryActivate(); return; }
                    if (m.button === Qt.RightButton || item.onlyMenu) {
                        if (item.hasMenu) {
                            const p = it.mapToItem(null, 0, it.height + 8);
                            item.display(tray.barWindow, p.x, p.y);
                        }
                        return;
                    }
                    item.activate();
                }
                onWheel: w => it.modelData.scroll(w.angleDelta.y, false)
            }
        }
    }

    // Mint's own icons (update manager, network, Bluetooth ...); the app opens its menu itself
    Repeater {
        model: XappTray.items
        delegate: Row {
            id: x
            required property var modelData
            visible: !tray.xappHidden(modelData)
            spacing: 3
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            Item {
                visible: x.modelData.icon !== ""
                width: 18; height: 18
                readonly property string src: x.modelData.icon.startsWith("/") ? "file://" + x.modelData.icon : Quickshell.iconPath(x.modelData.icon, true)
                IconImage { anchors.fill: parent; visible: parent.src !== ""; source: parent.src; asynchronous: true }
                Glyph { anchors.centerIn: parent; visible: parent.src === ""; text: Icons.app; size: 15; color: Theme.fg3 }
            }
            Txt { visible: text !== ""; anchors.verticalCenter: parent.verticalCenter; text: x.modelData.label; font.pixelSize: Theme.fontSmall }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onTapped: (p, button) => {
                    const o = x.mapToItem(null, 0, x.height + 8);
                    XappTray.press(x.modelData.id, button === Qt.RightButton ? 3 : button === Qt.MiddleButton ? 2 : 1, tray.barWindow.screen.x + o.x, tray.barWindow.screen.y + o.y);
                }
            }
            WheelHandler { onWheel: e => XappTray.scroll(x.modelData.id, e.angleDelta.y > 0 ? 1 : -1) }
        }
    }
}
