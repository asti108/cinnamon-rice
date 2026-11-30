import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs
import qs.common

Row {
    id: tray
    required property var barWindow
    spacing: 6
    visible: SystemTray.items.values.length > 0

    Repeater {
        model: SystemTray.items
        delegate: Item {
            id: it
            required property SystemTrayItem modelData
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
}
