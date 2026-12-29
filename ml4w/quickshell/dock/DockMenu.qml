import QtQuick
import Quickshell
import qs
import qs.common
import qs.services

// Right-click menu of a dock icon. Closes on a click elsewhere or Esc.
Overlay {
    id: menu
    name: "dockmenu"
    dim: false
    required property var dock
    property real centre: 0              // of the icon, in screen pixels
    property var rows: []

    function show(it, icon) {
        const r = [];
        for (const w of it.wins.slice(0, 8))
            r.push({ text: (Wm.titles[w] || it.name), icon: w === Wm.activeId ? Icons.check : Icons.app, run: () => Wm.command("raise-id " + w) });
        if (r.length) r.push({ sep: true });
        if (it.entry) {
            const acts = it.entry.actions || [];
            if (!acts.some(a => /^new/i.test(a.id || "") || /^new/i.test(a.name || ""))) r.push({ text: it.wins.length ? "New window" : "Open", icon: Icons.apps, run: () => dock.open(it, true) });
            for (const a of acts.slice(0, 6)) r.push({ text: a.name, icon: Icons.apps, run: () => Shell.launch(a, it.name) });
            const pinned = dock.pinIds.indexOf(it.entry.id) >= 0;
            r.push({ sep: true });
            r.push({ text: pinned ? "Remove from dock" : "Keep in dock", icon: pinned ? Icons.close : Icons.check, stay: true,
                     run: () => Shell.style("pins", ...(pinned ? dock.pinIds.filter(p => p !== it.entry.id) : dock.pinIds.concat([it.entry.id]))) });
        }
        if (it.wins.length) {
            if (!it.entry) r.pop();
            r.push({ sep: true });
            r.push({ text: it.wins.length > 1 ? "Close " + it.wins.length + " windows" : "Close", icon: Icons.close, danger: true, stay: true,
                     run: () => { for (const w of it.wins) Wm.command("close-id " + w); } });
        }
        rows = r;
        centre = (screen.width - dock.width) / 2 + icon.mapToItem(null, icon.width / 2, 0).x;
        Shell.open("dockmenu");
    }

    onOverlayOpened: card.forceActiveFocus()
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: Shell.close() }

    Card {
        id: card
        width: 260
        height: col.implicitHeight + 16
        x: Math.max(8, Math.min(parent.width - width - 8, Math.round(menu.centre - width / 2)))
        y: parent.height - menu.dock.height - (menu.dock.always ? 0 : 10) - height - 6
        color: Theme.surfaceHi
        focus: true
        Keys.onEscapePressed: Shell.close()
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Column {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
            Repeater {
                model: menu.rows
                delegate: Item {
                    id: row
                    required property var modelData
                    width: col.width
                    height: modelData.sep ? 9 : 32
                    Rectangle { visible: !!row.modelData.sep; anchors.centerIn: parent; width: parent.width - 12; height: 1; color: Theme.bg3 }
                    Rectangle {
                        visible: !row.modelData.sep
                        anchors.fill: parent
                        radius: 6
                        color: hov.hovered ? Theme.sel : "transparent"
                        readonly property color fg: hov.hovered ? Theme.selText : row.modelData.danger ? Theme.red : Theme.fg
                        Glyph { id: g; anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.icon || ""; size: 15; color: parent.fg }
                        Txt { anchors { left: g.right; leftMargin: 10; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: row.modelData.text || ""; color: parent.fg; elide: Text.ElideRight }
                        HoverHandler { id: hov }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { const f = row.modelData.run; if (row.modelData.stay) Shell.close(); else Shell.closeForLaunch(); f(); } }
                    }
                }
            }
        }
    }
}
