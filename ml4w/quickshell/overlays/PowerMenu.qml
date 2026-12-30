import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.common
import qs.services

// Super+Escape. Letters or ←/→ + Enter. Reboot and shut down ask for a second press.
Overlay {
    id: pm
    name: "power"
    property int sel: 0
    property int armed: -1

    readonly property var actions: [
        { key: "L", label: "Lock", icon: Icons.lock, color: Theme.blue, cmd: ["cinnamon-screensaver-command", "--lock"], confirm: false },
        { key: "E", label: "Log out", icon: Icons.logout, color: Theme.yellow, cmd: ["cinnamon-session-quit", "--logout", "--no-prompt"], confirm: true },
        { key: "S", label: "Suspend", icon: Icons.sleep, color: Theme.aqua, cmd: ["systemctl", "suspend"], confirm: false },
        { key: "R", label: "Reboot", icon: Icons.restart, color: Theme.orange, cmd: ["systemctl", "reboot"], confirm: true },
        { key: "P", label: "Shut down", icon: Icons.power, color: Theme.red, cmd: ["systemctl", "poweroff"], confirm: true }
    ]

    onOverlayOpened: { sel = 0; armed = -1; keys.forceActiveFocus(); }

    function trigger(i) {
        const a = actions[i];
        if (a.confirm && armed !== i) { armed = i; sel = i; disarm.restart(); return; }
        Shell.close();
        Quickshell.execDetached(a.cmd);
    }
    Timer { id: disarm; interval: 4000; onTriggered: pm.armed = -1 }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Left || e.key === Qt.Key_H) { pm.sel = (pm.sel + pm.actions.length - 1) % pm.actions.length; e.accepted = true; }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) { pm.sel = (pm.sel + 1) % pm.actions.length; e.accepted = true; }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { pm.trigger(pm.sel); e.accepted = true; }
            else if (e.key === Qt.Key_Escape) { Shell.close(); e.accepted = true; }
            else {
                const t = e.text.toUpperCase();
                const i = pm.actions.findIndex(a => a.key === t);
                if (i >= 0) { pm.trigger(i); e.accepted = true; }
            }
        }
    }

    Card {
        anchors.centerIn: parent
        width: row.implicitWidth + 40
        height: 190
        color: Theme.surfaceHi
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 14
            Repeater {
                model: pm.actions
                delegate: Rectangle {
                    id: btn
                    required property var modelData
                    required property int index
                    readonly property bool isSel: pm.sel === index
                    width: 110; height: 130
                    radius: Theme.radius
                    color: isSel ? Theme.sel : (h.hovered ? Theme.bg1 : "transparent")
                    border.width: pm.armed === index ? 2 : 0
                    border.color: modelData.color
                    HoverHandler { id: h; onHoveredChanged: if (hovered) pm.sel = btn.index }
                    Column {
                        anchors.centerIn: parent
                        spacing: 8
                        Glyph { anchors.horizontalCenter: parent.horizontalCenter; text: btn.modelData.icon; size: 38; color: btn.isSel ? Theme.selText : btn.modelData.color }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: pm.armed === btn.index ? "Again?" : btn.modelData.label; color: btn.isSel ? Theme.selText : Theme.fg0 }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: btn.modelData.key; color: btn.isSel ? Theme.selText2 : Theme.fg2; font.pixelSize: Theme.fontSmall }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pm.trigger(btn.index) }
                }
            }
        }
    }
}
