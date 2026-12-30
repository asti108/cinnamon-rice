import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs
import qs.common
import qs.services

// App launcher (Super+Space / Super+R).
//   text      fuzzy-search applications
//   = expr    calculator (Enter copies the result)
//   > cmd     run a shell command (Shift+Enter: in a terminal)
//   n text    quick note into the Trilium desktop inbox
//   ? query   search Trilium, Enter opens the note in the dashboard
Overlay {
    id: launcher
    name: "launcher"
    dim: false

    property var counts: ({})
    property var results: []
    property int sel: 0
    readonly property string q: field.text

    onOverlayOpened: {
        const prefill = Shell.launcherText;
        Shell.launcherText = "";
        field.text = prefill;
        field.input.forceActiveFocus();
        field.input.cursorPosition = field.text.length;   // keep a prefix like "n " or ">"
        recompute();
    }
    onOverlayClosed: field.text = ""

    function score(e, query) {
        const name = (e.name || "").toLowerCase();
        if (!query) return 1 + (counts[e.id] || 0);
        let best = 0;
        const hay = [name, (e.genericName || "").toLowerCase(), (e.keywords || []).join(" ").toLowerCase(), (e.execString || "").toLowerCase().split(" ")[0].split("/").pop()];
        for (let i = 0; i < hay.length; i++) {
            const h = hay[i];
            if (!h) continue;
            let s = 0;
            if (h === query) s = 100;
            else if (h.startsWith(query)) s = 80;
            else if (h.split(/[\s\-_.]+/).some(w => w.startsWith(query))) s = 60;
            else if (h.indexOf(query) !== -1) s = 40;
            else {
                let j = 0;
                for (let k = 0; k < h.length && j < query.length; k++) if (h[k] === query[j]) j++;
                if (j === query.length) s = 15;
            }
            if (i > 0) s *= 0.7;
            best = Math.max(best, s);
        }
        return best ? best + Math.min(20, (counts[e.id] || 0) * 2) : 0;
    }

    function calc(expr) {
        if (!/^[\d\s+\-*/().,%^]+$/.test(expr)) return null;
        try {
            const v = Function("\"use strict\"; return (" + expr.replace(/,/g, ".").replace(/\^/g, "**") + ");")();
            return (typeof v === "number" && isFinite(v)) ? String(Math.round(v * 1e10) / 1e10) : null;
        } catch (e) { return null; }
    }

    function recompute() {
        const t = q;
        let r = [];
        if (t.startsWith("=")) {
            const v = calc(t.slice(1));
            r = [{ kind: "calc", title: v === null ? "…" : v, sub: v === null ? "Type an expression, e.g. =12*7.5" : "Enter copies the result", icon: Icons.calculator, value: v }];
        } else if (t.startsWith(">")) {
            const c = t.slice(1).trim();
            r = [{ kind: "run", title: c ? "Run: " + c : "Run a command", sub: "Enter: run · Shift+Enter: run in terminal", icon: Icons.term, value: c }];
        } else if (/^n\s/.test(t)) {
            const n = t.slice(2).trim();
            r = [{ kind: "note", title: n ? "Note: " + n : "Quick note", sub: Trilium.configured ? "Enter saves it into the Trilium desktop inbox" : "Enter saves it locally (Trilium not connected yet)", icon: Icons.noteAdd, value: n }];
        } else if (t.startsWith("?")) {
            r = noteHits.length ? noteHits : [{ kind: "info", title: t.length > 1 ? "Searching Trilium…" : "Search Trilium", sub: Trilium.status === "online" ? "Type to search all notes" : "Trilium is " + Trilium.status, icon: Icons.search }];
            if (t.length > 1) noteSearch.restart();
        } else {
            const query = t.trim().toLowerCase();
            const apps = DesktopEntries.applications.values.filter(e => !e.noDisplay);
            const scored = [];
            for (const e of apps) {
                const s = score(e, query);
                if (s > 0) scored.push({ s: s, e: e });
            }
            scored.sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name));
            r = scored.slice(0, 40).map(x => ({ kind: "app", title: x.e.name, sub: x.e.genericName || x.e.comment || "", iconName: x.e.icon, entry: x.e }));
            if (!r.length && t.trim()) r = [{ kind: "info", title: "No app matches “" + t.trim() + "”", sub: "Start with > to run it as a command, n for a note, ? to search Trilium", icon: Icons.info }];
        }
        results = r;
        sel = Math.min(sel, Math.max(0, r.length - 1));
        if (!t) sel = 0;
    }

    property var noteHits: []
    Timer {
        id: noteSearch
        interval: 350
        onTriggered: {
            const query = launcher.q.slice(1).trim();
            if (!query) return;
            Trilium.search(query, function (res) {
                if (!launcher.q.startsWith("?")) return;
                launcher.noteHits = (res || []).map(n => ({ kind: "trilium", title: n.title, sub: "Trilium note", icon: Icons.note, value: n.noteId }));
                if (!launcher.noteHits.length) launcher.noteHits = [{ kind: "info", title: res === null ? "Trilium is not reachable" : "No matches", sub: "", icon: Icons.info }];
                launcher.recompute();
            });
        }
    }
    onQChanged: { if (!q.startsWith("?")) noteHits = []; sel = 0; recompute(); }

    // DesktopEntries scans in the background on first use: start it now, and refresh the
    // results when it finishes (or apps get installed) so the first search isn't empty
    Component.onCompleted: DesktopEntries.applications.values.length
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { launcher.recompute(); }
    }

    IpcHandler {
        target: "launcherinfo"
        function first(): string { const r = launcher.results; return JSON.stringify({ count: r.length, id: r.length && r[0].entry ? r[0].entry.id : "", kind: r.length ? r[0].kind : "" }); }
    }

    function activate(shift) {
        const it = results[sel];
        if (!it) return;
        switch (it.kind) {
        case "app":
            counts[it.entry.id] = (counts[it.entry.id] || 0) + 1;
            countsFile.setText(JSON.stringify(counts));
            Shell.launch(it.entry);
            Shell.closeForLaunch();
            return;
        case "calc":
            if (it.value !== null) Quickshell.clipboardText = it.value;
            break;
        case "run":
            if (!it.value) return;
            if (shift) Quickshell.execDetached([Config.terminal, "-e", "sh", "-c", it.value + "; exec bash"]);
            else Shell.run(it.value);
            Shell.closeForLaunch();
            return;
        case "note":
            if (!it.value) return;
            Trilium.quickNote(it.value);
            break;
        case "trilium":
            Shell.dashboardFocus = "notes";
            Shell.pendingNoteId = it.value;
            Shell.open("dashboard");
            return;
        default:
            return;
        }
        Shell.close();
    }

    FileView {
        id: countsFile
        path: Config.stateDir + "/launcher.json"
        printErrors: false
        onLoaded: { try { launcher.counts = JSON.parse(text()) || {}; } catch (e) {} }
    }

    Card {
        id: box
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.18
        width: Math.min(520, parent.width - 80)
        height: Math.min(parent.height * (0.5), 64 + Math.max(1, launcher.results.length) * 52 + (34))
        color: Theme.surfaceHi


        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            Field {
                id: field
                Layout.fillWidth: true
                Private { active: /^(\?|>|n\s)/.test(launcher.q) }
                implicitHeight: 40
                icon: Icons.search
                fontSize: Theme.fontBig
                placeholder: "Apps   = calc   > command   n note   ? Trilium"
                onAccepted: launcher.activate(false)
                input.Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier;
                    if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab || (ctrl && (e.key === Qt.Key_J || e.key === Qt.Key_N))) {
                        launcher.sel = Math.min(launcher.results.length - 1, launcher.sel + 1); e.accepted = true;
                    } else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || (ctrl && (e.key === Qt.Key_K || e.key === Qt.Key_P))) {
                        launcher.sel = Math.max(0, launcher.sel - 1); e.accepted = true;
                    } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ShiftModifier)) {
                        launcher.activate(true); e.accepted = true;
                    } else if (e.key >= Qt.Key_F1 && e.key <= Qt.Key_F4) {
                        const i = e.key - Qt.Key_F1;
                        if (i < launcher.results.length) { launcher.sel = i; launcher.activate(false); }
                        e.accepted = true;
                    } else if (e.key === Qt.Key_Escape) {
                        Shell.close(); e.accepted = true;
                    }
                }
            }
            ListView {
                id: lv
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: launcher.results
                currentIndex: launcher.sel
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0
                delegate: Rectangle {
                    id: d
                    required property var modelData
                    required property int index
                    width: lv.width
                    height: 50
                    radius: Theme.radiusSmall
                    color: index === launcher.sel ? Theme.sel : (hov.hovered ? Theme.bg1 : "transparent")
                    HoverHandler { id: hov }
                    Item {
                        id: iconBox
                        width: 32; height: 32
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        IconImage {
                            anchors.fill: parent
                            visible: d.modelData.kind === "app"
                            source: d.modelData.kind === "app" ? Quickshell.iconPath(d.modelData.iconName || "application-x-executable", "application-x-executable") : ""
                            asynchronous: true
                        }
                        Glyph {
                            anchors.centerIn: parent
                            visible: d.modelData.kind !== "app"
                            text: d.modelData.icon || ""
                            size: 22
                            color: d.index === launcher.sel ? Theme.selText : Theme.fg
                        }
                    }
                    Column {
                        anchors.left: iconBox.right
                        anchors.leftMargin: 12
                        anchors.right: keycap.visible ? keycap.left : parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Txt { width: parent.width; text: d.modelData.title; color: d.index === launcher.sel ? Theme.selText : Theme.fg; font.pixelSize: Theme.fontSize + 1; Private { active: ["app", "calc", "info"].indexOf(d.modelData.kind) < 0 } }
                        Txt { width: parent.width; text: d.modelData.sub || ""; visible: text !== ""; color: d.index === launcher.sel ? Theme.selText2 : Theme.fg4; font.pixelSize: Theme.fontSmall; Private { active: ["app", "calc", "info"].indexOf(d.modelData.kind) < 0 } }
                    }
                    Rectangle {
                        id: keycap
                        visible: d.index < 4 && d.modelData.kind !== "info"
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28; height: 26
                        radius: 5
                        color: d.index === launcher.sel ? Qt.alpha(Theme.bg0h, 0.22) : Theme.bg2
                        Txt { anchors.centerIn: parent; text: "F" + (d.index + 1); font.pixelSize: Theme.fontSmall; color: d.index === launcher.sel ? Theme.selText : Theme.fg3 }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { launcher.sel = d.index; launcher.activate(false); }
                    }
                }
            }
            Txt {
                Layout.alignment: Qt.AlignRight
                Layout.preferredHeight: 18
                text: "↑ ↓ select    F1-F4 open    ⏎ start    Esc close"
                color: Theme.fg4
                font.pixelSize: Theme.fontSmall
            }
        }
    }
}
