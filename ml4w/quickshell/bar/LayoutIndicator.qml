import QtQuick
import qs
import qs.common
import qs.services

IconButton {
    size: 24
    iconSize: 14
    icon: Wm.paused ? Icons.pause : Wm.floating ? Icons.layoutFloat
        : Wm.layout === "grid" ? Icons.layoutGrid : Wm.layout === "monocle" ? Icons.layoutMono : Icons.layoutTall
    fg: Wm.paused ? Theme.orange : Theme.fg3
    visible: Wm.online
    onClicked: Wm.command("layout next")
    onRightClicked: Wm.command("pause")
}
