import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs
import qs.common
import qs.services

// Dock. "auto": lies under the windows, so it shows on free workspaces and with Super+D;
// "always": keeps its own strip of the screen. Click: focus or start, middle click: new window,
// right click: menu. Pinned apps: rice.json "dockApps": ["firefox", "alacritty", ...] (.desktop ids).
PanelWindow {
    id: dock
    readonly property bool always: Config.dock === "always"
    readonly property int cell: 44
    screen: Quickshell.screens[0]
    visible: Shell.dockVisible && Config.dock !== "off" && Shell.overlay !== "dashboard" && (always || Shell.desktopVisible)
    anchors { bottom: true }
    margins { bottom: always ? 0 : 10 }
    implicitWidth: Math.max(60, row.implicitWidth + 20)
    implicitHeight: 58 + (always ? 8 : 0)
    exclusionMode: always ? ExclusionMode.Auto : ExclusionMode.Ignore
    aboveWindows: always
    focusable: false
    color: "transparent"

    property string browserId: ""
    Process {
        running: true
        command: ["xdg-settings", "get", "default-web-browser"]
        stdout: StdioCollector { onStreamFinished: dock.browserId = text.trim().replace(/\.desktop$/, "") }
    }

    readonly property var entries: DesktopEntries.applications.values

    function low(s) { return (s || "").toLowerCase(); }
    // .desktop entry for an id, command or window class
    function find(names) {
        const want = names.map(low).filter(n => n);
        const tests = [
            (e, n) => low(e.id) === n,
            (e, n) => low(e.startupClass) === n,
            (e, n) => low(e.id).split(".").pop() === n,
            (e, n) => low((e.command && e.command[0]) || "").split("/").pop() === n,
            (e, n) => low(e.name) === n
        ];
        for (const t of tests)
            for (const n of want)
                for (const e of entries) if (!e.noDisplay && t(e, n)) return e;
        return null;
    }
    readonly property var pinIds: {
        const out = [];
        const pins = Config.dockApps.length ? Config.dockApps : [browserId, Config.terminal.split(" ")[0], Config.fileManager];
        for (const p of pins) { const e = p ? find([String(p).replace(/\.desktop$/, "")]) : null; if (e && out.indexOf(e.id) < 0) out.push(e.id); }
        return out;
    }
    DockMenu { id: menu; dock: dock }
    // for `rice-ml4w selftest`: what is where (screen pixels)
    IpcHandler {
        target: "dockinfo"
        function list(): string {
            const out = [];
            for (let i = 0; i < icons.count; i++) {
                const d = icons.itemAt(i), p = d.mapToItem(null, d.width / 2, d.height / 2);
                out.push({ key: d.modelData.key, windows: d.modelData.wins.length, x: Math.round((dock.screen.width - dock.width) / 2 + p.x),
                           y: Math.round(dock.screen.height - dock.height - (dock.always ? 0 : 10) + p.y) });
            }
            return JSON.stringify({ visible: dock.visible, icons: out, pins: dock.pinIds, files: (dock.find([Config.fileManager]) || {}).id || "" });
        }
    }
    readonly property var items: {
        const out = [], byId = {};
        const pins = Config.dockApps.length ? Config.dockApps : [browserId, Config.terminal.split(" ")[0], Config.fileManager];
        for (const p of pins) {
            const e = p ? find([String(p).replace(/\.desktop$/, "")]) : null;
            if (e && !byId[e.id]) { byId[e.id] = { key: e.id, name: e.name, icon: e.icon, entry: e, wins: [] }; out.push(byId[e.id]); }
        }
        for (const w of Wm.apps) {
            const e = find([w.class, w.instance]);
            const k = e ? e.id : "class:" + low(w.class || w.instance);
            if (!byId[k]) { byId[k] = { key: k, name: e ? e.name : (w.class || "Window"), icon: e ? e.icon : low(w.class), entry: e, wins: [] }; out.push(byId[k]); }
            byId[k].wins.push(w.id);
        }
        return out;
    }
    function open(it, fresh) {
        if (it.wins.length && !fresh) {
            const i = it.wins.indexOf(Wm.activeId);      // clicking again walks through its windows
            Wm.command("raise-id " + it.wins[(i + 1) % it.wins.length]);
        } else if (it.entry) {
            Shell.launch(it.entry);
        }
    }

    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 58
        radius: Theme.radius + 2
        color: Theme.surface
        border.color: Theme.border
        border.width: 1
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 4
            Item {
                width: dock.cell; height: dock.cell
                Rectangle { anchors.fill: parent; radius: Theme.radiusSmall; color: ah.hovered ? Theme.bg2 : "transparent" }
                Glyph { anchors.centerIn: parent; text: Icons.apps; size: 22; color: Theme.accent }
                HoverHandler { id: ah }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Shell.toggle("launcher") }
            }
            Rectangle { width: 1; height: 28; anchors.verticalCenter: parent.verticalCenter; color: Theme.bg3; visible: dock.items.length > 0 }
            Repeater {
                id: icons
                model: dock.items
                delegate: Item {
                    id: it
                    required property var modelData
                    readonly property bool running: modelData.wins.length > 0
                    readonly property bool active: modelData.wins.indexOf(Wm.activeId) >= 0
                    width: dock.cell; height: dock.cell
                    Rectangle { anchors.fill: parent; radius: Theme.radiusSmall; color: ih.hovered ? Theme.bg2 : "transparent" }
                    IconImage {
                        id: img
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -2
                        implicitSize: 30
                        scale: ih.hovered ? 1.12 : 1
                        visible: String(source) !== ""
                        source: Quickshell.iconPath(it.modelData.icon || "application-x-executable", true)
                            || Quickshell.iconPath("application-x-executable", true)
                        asynchronous: true
                        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                    }
                    Glyph { anchors.centerIn: parent; visible: !img.visible; text: Icons.app; size: 26; color: Theme.fg3 }
                    Rectangle {
                        visible: it.running
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: it.active ? 16 : 5; height: 4; radius: 2
                        color: Theme.accent
                        Behavior on width { NumberAnimation { duration: Theme.anim } }
                    }
                    HoverHandler { id: ih }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: m => {
                            if (m.button === Qt.RightButton) menu.show(it.modelData, it);
                            else dock.open(it.modelData, m.button === Qt.MiddleButton);
                        }
                    }
                }
            }
        }
    }
}
