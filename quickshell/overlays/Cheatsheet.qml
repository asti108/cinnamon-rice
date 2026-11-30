import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.common
import qs.services

// Super+/ : every keybinding, read from the same keybinds.json the installer applies.
Overlay {
    id: cs
    name: "keys"
    property var groups: []

    onOverlayOpened: { file.reload(); content.forceActiveFocus(); }

    function pretty(acc) {
        return acc.replace(/<Super>/g, "Super + ").replace(/<Shift>/g, "Shift + ").replace(/<(Control|Primary)>/g, "Ctrl + ")
            .replace(/<Alt>/g, "Alt + ").replace(/Return$/, "Enter").replace(/slash$/, "/").replace(/comma$/, ",")
            .replace(/period$/, ".").replace(/space$/, "Space").replace(/Escape$/, "Esc").replace(/Left$/, "←")
            .replace(/Right$/, "→").replace(/Up$/, "↑").replace(/Down$/, "↓").replace(/bracketleft$/, "[").replace(/bracketright$/, "]")
            .replace(/\+ ([a-z])$/, (m, c) => "+ " + c.toUpperCase());
    }

    FileView {
        id: file
        path: Config.riceRoot + "/cinnamon/keybinds.json"
        printErrors: false
        onLoaded: {
            try {
                const list = JSON.parse(text()).bindings || [];
                const g = {};
                const order = [];
                for (const b of list) {
                    if (b.hidden) continue;
                    if (!g[b.group]) { g[b.group] = []; order.push(b.group); }
                    g[b.group].push({ keys: (b.keys || []).map(cs.pretty).join("  /  "), desc: b.desc });
                }
                cs.groups = order.map(n => ({ name: n, items: g[n] }));
            } catch (e) { cs.groups = []; }
        }
    }

    Card {
        id: content
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 1330)
        height: Math.min(parent.height - 80, flow.implicitHeight + 70)
        color: Theme.surfaceHi
        focus: true
        Keys.onEscapePressed: Shell.close()
        Keys.onPressed: e => { if (e.key === Qt.Key_Slash || e.key === Qt.Key_Question || e.key === Qt.Key_Q) { Shell.close(); e.accepted = true; } }
        Txt {
            id: head
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 18
            text: Icons.keyboard + "  Keybindings"
            font.pixelSize: Theme.fontBig
            font.bold: true
            color: Theme.accent
        }
        Flickable {
            anchors.top: head.bottom
            anchors.topMargin: 12
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 18
            contentHeight: flow.implicitHeight
            clip: true
            Flow {
                id: flow
                width: parent.width
                spacing: 22
                Repeater {
                    model: cs.groups
                    delegate: Column {
                        required property var modelData
                        width: 420
                        spacing: 5
                        Txt { text: modelData.name; color: Theme.orange; font.bold: true }
                        Repeater {
                            model: modelData.items
                            delegate: RowLayout {
                                required property var modelData
                                width: 420
                                Txt { Layout.preferredWidth: 236; Layout.maximumWidth: 236; text: modelData.keys; color: Theme.fg; font.pixelSize: Theme.fontSmall + 1 }
                                Txt { Layout.fillWidth: true; text: modelData.desc; color: Theme.fg3; font.pixelSize: Theme.fontSmall + 1 }
                            }
                        }
                    }
                }
            }
        }
    }
}
