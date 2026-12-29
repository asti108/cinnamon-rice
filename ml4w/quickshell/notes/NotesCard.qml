import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.common
import qs.services
import "../lib/md.js" as Md

// Notes widget backed by Trilium (see services/Trilium.qml). Local-first: typing is saved
// on disk immediately and pushed to Trilium a moment later or when it is reachable again.
Card {
    id: card
    property bool large: false
    property string mode: "list"         // list | edit | view | search
    property string key: ""              // draft key being edited
    property var view: ({ title: "", html: "", noteId: "" })
    property bool loadingFields: false
    property bool confirmDelete: false
    property string notice: ""

    border.color: activeFocus || editor.activeFocus || titleField.input.activeFocus || searchField.input.activeFocus ? Theme.accent : Theme.border
    focus: true
    activeFocusOnTab: true

    // ------------------------------------------------------------ data
    readonly property var items: {
        Trilium.revision;
        const out = [];
        const seen = {};
        const ds = Trilium.drafts;
        for (const k of Object.keys(ds)) {
            const d = ds[k];
            if (!d.noteId && (d.title || d.text)) out.push({ key: k, noteId: "", title: d.title || Md.deriveTitle(d.text) || "Untitled", when: d.updatedAt, local: true, dirty: true });
        }
        out.sort((a, b) => b.when - a.when);
        for (const n of Trilium.notes) {
            seen[n.noteId] = true;
            const d = ds[n.noteId];
            out.push({ key: n.noteId, noteId: n.noteId, title: (d && d.dirty && d.title) ? d.title : n.title, when: Date.parse(String(n.utcDateModified).replace(" ", "T")) || 0, local: false, dirty: !!(d && d.dirty) });
        }
        for (const k of Object.keys(ds)) {
            const d = ds[k];
            if (d.noteId && d.dirty && !seen[d.noteId]) out.push({ key: k, noteId: d.noteId, title: d.title || "Untitled", when: d.updatedAt, local: false, dirty: true });
        }
        return out;
    }
    readonly property var current: Trilium.drafts[card.key] || null

    // ------------------------------------------------------------ actions
    function dropEmptyDraft() {
        const d = Trilium.drafts[card.key];
        if (d && !d.noteId && !d.text.trim() && !d.title.trim()) {
            Trilium.discardDraft(card.key);
            return true;
        }
        return false;
    }
    // used when the dashboard closes: an untouched new note just disappears
    function closeEmpty() {
        flush();
        if (dropEmptyDraft()) { card.key = ""; card.mode = "list"; }
    }
    function newNote() {
        flush();
        dropEmptyDraft();
        card.key = Trilium.createDraft();
        loadFields();
        card.mode = "edit";
        editor.forceActiveFocus();
    }
    function openItem(it) {
        if (!it) return;
        flush();
        dropEmptyDraft();
        card.confirmDelete = false;
        if (it.local || it.dirty) {
            card.key = it.key;
            loadFields();
            card.mode = "edit";
            editor.forceActiveFocus();
            return;
        }
        card.notice = "Loading…";
        Trilium.open(it.noteId, function (r) {
            card.notice = "";
            if (r.error) { card.notice = r.error; return; }
            if (r.editable) {
                card.key = r.key;
                loadFields();
                card.mode = "edit";
                editor.forceActiveFocus();
            } else {
                card.view = { title: r.title, html: r.protected ? "<p><i>This note is protected (encrypted) and can only be opened in Trilium.</i></p>" : r.html, noteId: it.noteId };
                card.mode = "view";
                card.forceActiveFocus();
            }
        });
    }
    function loadFields() {
        const d = Trilium.drafts[card.key];
        card.loadingFields = true;
        titleField.text = d ? d.title : "";
        editor.text = d ? d.text : "";
        card.loadingFields = false;
    }
    function flush() {
        if (card.mode !== "edit" || card.loadingFields) return;
        typing.stop();
        if (!card.key || !Trilium.drafts[card.key]) {
            if (!editor.text.trim() && !titleField.text.trim()) return;
            card.key = Trilium.createDraft();      // never drop typed text, even if its draft vanished
        }
        Trilium.editDraft(card.key, titleField.text, editor.text);
    }
    function startSearch() {
        flush();
        card.mode = "search";
        searchField.input.forceActiveFocus();
        searchField.input.selectAll();
    }
    function doSearch(q) {
        if (!q.trim()) { results.model = []; return; }
        card.notice = "Searching…";
        Trilium.search(q, function (r) {
            card.notice = r === null ? (Trilium.status === "online" ? "Search failed" : "Trilium is not reachable") : (r.length ? "" : "No matches");
            results.model = (r || []).map(n => ({ key: n.noteId, noteId: n.noteId, title: n.title, when: Date.parse(String(n.utcDateModified).replace(" ", "T")) || 0, local: false, dirty: false }));
            results.currentIndex = 0;
        });
    }
    function step(delta) {
        const list = card.items;
        if (!list.length) return;
        let i = list.findIndex(x => x.key === card.key || (card.mode === "view" && x.noteId === card.view.noteId));
        i = Math.max(0, Math.min(list.length - 1, (i < 0 ? 0 : i + delta)));
        openItem(list[i]);
    }
    function deleteCurrent() {
        if (card.mode !== "edit" || !card.key) return;     // never delete something that is not open in the editor
        if (!card.confirmDelete) { card.confirmDelete = true; confirmTimer.restart(); return; }
        card.confirmDelete = false;
        Trilium.remove(card.key);
        card.key = "";
        card.mode = "list";
    }
    function openExternal() {
        const id = card.mode === "view" ? card.view.noteId : (card.current ? card.current.noteId : "");
        Trilium.openExternal(id);
        Shell.closeForLaunch();
    }
    function focusEditor() {
        if (card.mode === "edit") editor.forceActiveFocus();
        else if (card.mode === "search") searchField.input.forceActiveFocus();
        else card.forceActiveFocus();
    }

    Timer { id: typing; interval: 300; onTriggered: card.flush() }
    Timer { id: confirmTimer; interval: 3000; onTriggered: card.confirmDelete = false }
    Connections {
        target: Trilium
        function onRekeyed(oldKey, newKey) { if (card.key === oldKey) card.key = newKey; }
        function onConflictCopy(title) { card.notice = "Changed in Trilium meanwhile – saved as “" + title + "”"; }
    }

    // ------------------------------------------------------------ layout
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Glyph { text: Icons.notebook; size: 16; color: Theme.accent }
            Txt { text: "Notes"; font.bold: true; color: Theme.fg0 }
            Rectangle {
                Layout.leftMargin: 4
                Layout.preferredHeight: 20
                Layout.preferredWidth: stRow.implicitWidth + 12
                radius: 10
                color: Theme.bg1
                Row {
                    id: stRow
                    anchors.centerIn: parent
                    spacing: 4
                    Glyph {
                        size: 12
                        text: Trilium.status === "online" ? (Trilium.pending ? Icons.cloudSync : Icons.cloudOk)
                            : Trilium.status === "auth" || Trilium.status === "error" ? Icons.cloudAlert : Icons.cloudOff
                        color: Trilium.status === "online" ? (Trilium.pending ? Theme.yellow : Theme.green)
                            : Trilium.status === "auth" || Trilium.status === "error" ? Theme.red : Theme.fg4
                    }
                    Txt {
                        font.pixelSize: Theme.fontSmall
                        color: Theme.fg3
                        text: {
                            const p = Trilium.pending;
                            switch (Trilium.status) {
                            case "online": return p ? p + " to sync" : "Trilium";
                            case "connecting": return "connecting";
                            case "offline": return p ? "offline · " + p + " queued" : "offline";
                            case "auth": return "token rejected";
                            case "error": return "error";
                            default: return "local only";
                            }
                        }
                    }
                }
            }
            Item { Layout.fillWidth: true }
            IconButton { icon: Icons.list; size: 26; active: card.mode === "list"; visible: !card.large; onClicked: { card.flush(); card.dropEmptyDraft(); card.mode = "list"; Trilium.refresh(); } }
            IconButton { icon: Icons.search; size: 26; active: card.mode === "search"; onClicked: card.startSearch() }
            IconButton { icon: Icons.noteAdd; size: 26; onClicked: card.newNote() }
            IconButton { icon: Icons.openExt; size: 26; visible: Config.triliumUrl !== ""; onClicked: card.openExternal() }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            // ---------------------------------------------------- list (always visible in large mode)
            Rectangle {
                Layout.fillHeight: true
                Layout.fillWidth: !card.large
                Layout.preferredWidth: card.large ? 250 : -1
                visible: card.large || card.mode === "list" || card.mode === "search"
                radius: Theme.radiusSmall
                color: Theme.bg0h
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 6
                    Field {
                        id: searchField
                        Layout.fillWidth: true
                        visible: card.mode === "search"
                        icon: Icons.search
                        placeholder: "Search all of Trilium"
                        Private { active: searchField.text !== "" }
                        onAccepted: {
                            if (results.count && results.currentIndex >= 0 && results.model[results.currentIndex] && searchField.text === searchTimer.lastQuery) card.openItem(results.model[results.currentIndex]);
                            else card.doSearch(text);
                        }
                        input.onTextChanged: searchTimer.restart()
                        input.Keys.onDownPressed: results.incrementCurrentIndex()
                        input.Keys.onUpPressed: results.decrementCurrentIndex()
                        input.Keys.onEscapePressed: { card.mode = card.key ? "edit" : "list"; card.focusEditor(); }
                        Timer { id: searchTimer; property string lastQuery: ""; interval: 450; onTriggered: { lastQuery = searchField.text; card.doSearch(searchField.text); } }
                    }
                    ListView {
                        id: results
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: card.mode === "search"
                        clip: true
                        model: []
                        boundsBehavior: Flickable.StopAtBounds
                        highlightMoveDuration: 0
                        delegate: NoteRow { width: results.width; selected: ListView.isCurrentItem; onPicked: card.openItem(modelData) }
                    }
                    ListView {
                        id: list
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: card.mode !== "search"
                        clip: true
                        model: card.items
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: NoteRow {
                            width: list.width
                            selected: (card.mode === "edit" && modelData.key === card.key) || (card.mode === "view" && modelData.noteId === card.view.noteId)
                            onPicked: card.openItem(modelData)
                        }
                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 20
                            visible: list.count === 0
                            spacing: 6
                            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "No notes yet"; color: Theme.fg4 }
                            Txt {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                elide: Text.ElideNone
                                text: Trilium.configured ? "Ctrl+N or the + button starts one" : "Not connected to Trilium yet: notes stay on this laptop until you run  rice-ml4w trilium"
                                color: Theme.bg4
                                font.pixelSize: Theme.fontSmall
                            }
                        }
                    }
                }
            }

            // ---------------------------------------------------- editor
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: card.mode === "edit"
                spacing: 6
                Field {
                    id: titleField
                    Layout.fillWidth: true
                    placeholder: "Title (optional – first line is used)"
                    fontSize: Theme.fontSize + 1
                    input.font.bold: true
                    input.onTextChanged: if (!card.loadingFields) typing.restart()
                    input.Keys.onReturnPressed: editor.forceActiveFocus()
                    input.Keys.onDownPressed: editor.forceActiveFocus()
                    Private {}
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radiusSmall
                    color: Theme.bg0h
                    border.width: 1
                    border.color: editor.activeFocus ? Theme.bg3 : "transparent"
                    Private {}
                    Flickable {
                        id: flick
                        anchors.fill: parent
                        anchors.margins: 10
                        contentWidth: width
                        contentHeight: editor.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        function ensureVisible(r) {
                            if (contentY >= r.y) contentY = r.y;
                            else if (contentY + height <= r.y + r.height) contentY = r.y + r.height - height;
                        }
                        TextEdit {
                            id: editor
                            width: flick.width
                            color: Theme.fg
                            selectionColor: Theme.bg3
                            selectedTextColor: Theme.fg0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            wrapMode: TextEdit.Wrap
                            textFormat: TextEdit.PlainText
                            selectByMouse: true
                            persistentSelection: true
                            tabStopDistance: 28
                            onTextChanged: if (!card.loadingFields) typing.restart()
                            onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)
                            Keys.onPressed: e => {
                                // Continue lists on Enter
                                if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) {
                                    const before = text.slice(0, cursorPosition);
                                    const line = before.slice(before.lastIndexOf("\n") + 1);
                                    const m = /^(\s*)([-*] \[[ xX]\] |[-*] |(\d+)[.)] )(.*)$/.exec(line);
                                    if (m) {
                                        e.accepted = true;
                                        if (!m[4].trim()) {   // empty item ends the list
                                            const start = cursorPosition - line.length;
                                            remove(start, cursorPosition);
                                            insert(start, "\n");
                                            return;
                                        }
                                        let bullet = m[2];
                                        if (m[3]) bullet = (parseInt(m[3]) + 1) + m[2].slice(m[3].length);
                                        else if (/\[[xX]\]/.test(bullet)) bullet = bullet.replace(/\[[xX]\]/, "[ ]");
                                        insert(cursorPosition, "\n" + m[1] + bullet);
                                    }
                                } else if (e.key === Qt.Key_Tab) {
                                    e.accepted = true;
                                    insert(cursorPosition, "  ");
                                }
                            }
                            Txt {
                                visible: !editor.text && !editor.preeditText
                                width: parent.width
                                wrapMode: Text.WordWrap
                                elide: Text.ElideNone
                                color: Theme.bg4
                                text: "Write…\n\n# heading   - list   - [ ] to-do   **bold**   *italic*   `code`\nSaved locally as you type and synced to Trilium."
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Txt {
                        Layout.fillWidth: true
                        font.pixelSize: Theme.fontSmall
                        color: card.notice ? Theme.orange : Theme.fg4
                        text: {
                            if (card.notice) return card.notice;
                            const c = card.current;
                            if (!c) return "";
                            if (!c.text.trim() && !c.title.trim()) return "Empty notes are not saved";
                            if (c.dirty) return Trilium.status === "online" ? "Saving…" : "Saved on this laptop – will sync when Trilium is reachable";
                            return "Saved to Trilium";
                        }
                    }
                    Txt {
                        visible: card.confirmDelete
                        text: "Delete again to move it to Trilium's trash"
                        color: Theme.red
                        font.pixelSize: Theme.fontSmall
                    }
                    IconButton { icon: Icons.trash; size: 24; fg: card.confirmDelete ? Theme.bg0 : Theme.fg4; active: card.confirmDelete; onClicked: card.deleteCurrent() }
                }
            }

            // ---------------------------------------------------- read-only viewer
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: card.mode === "view"
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Glyph { text: Icons.lockOutline; size: 14; color: Theme.fg4 }
                    Txt { Layout.fillWidth: true; text: card.view.title; font.bold: true; color: Theme.fg0 }
                    IconButton { icon: Icons.close; size: 24; onClicked: { card.mode = "list"; card.forceActiveFocus(); } }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radiusSmall
                    color: Theme.bg0h
                    Private {}
                    Flickable {
                        id: vflick
                        anchors.fill: parent
                        anchors.margins: 12
                        contentHeight: viewer.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Text {
                            id: viewer
                            width: vflick.width
                            textFormat: Text.RichText
                            wrapMode: Text.Wrap
                            color: Theme.fg
                            linkColor: Theme.blue
                            font.family: Theme.fontProse
                            font.pixelSize: Theme.fontSize
                            text: card.view.html
                            onLinkActivated: l => { if (/^(https?|mailto):/.test(l)) Qt.openUrlExternally(l); }
                        }
                    }
                }
                Txt {
                    Layout.fillWidth: true
                    text: "Read-only here: this note was made or edited in Trilium. Ctrl+O opens it in Trilium."
                    color: Theme.fg4
                    font.pixelSize: Theme.fontSmall
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
            }

            // ---------------------------------------------------- empty right pane in large mode
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: card.large && (card.mode === "list" || card.mode === "search")
                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; text: Icons.note; size: 40; color: Theme.bg3 }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Ctrl+N new · Ctrl+F search · Ctrl+↑/↓ browse"; color: Theme.fg4; font.pixelSize: Theme.fontSmall }
                }
            }
        }
    }

    Keys.onPressed: e => {
        const ctrl = e.modifiers & Qt.ControlModifier;
        if (ctrl && e.key === Qt.Key_N) { card.newNote(); e.accepted = true; }
        else if (ctrl && e.key === Qt.Key_F) { card.startSearch(); e.accepted = true; }
        else if (ctrl && e.key === Qt.Key_S) { card.flush(); Trilium.sync(); e.accepted = true; }
        else if (ctrl && e.key === Qt.Key_O) { card.openExternal(); e.accepted = true; }
        else if (ctrl && e.key === Qt.Key_L) { card.flush(); card.dropEmptyDraft(); card.mode = "list"; card.forceActiveFocus(); e.accepted = true; }
        else if (ctrl && e.key === Qt.Key_Up) { card.step(-1); e.accepted = true; }
        else if (ctrl && e.key === Qt.Key_Down) { card.step(1); e.accepted = true; }
        else if (ctrl && e.key === Qt.Key_Delete) { card.deleteCurrent(); e.accepted = true; }
        else if (!ctrl && card.mode === "list" && (e.key === Qt.Key_Down || e.key === Qt.Key_J)) { list.incrementCurrentIndex(); e.accepted = true; }
        else if (!ctrl && card.mode === "list" && (e.key === Qt.Key_Up || e.key === Qt.Key_K)) { list.decrementCurrentIndex(); e.accepted = true; }
        else if (!ctrl && card.mode === "list" && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { card.openItem(card.items[list.currentIndex]); e.accepted = true; }
    }
    TapHandler { onTapped: if (card.mode !== "edit") card.forceActiveFocus() }
    Component.onDestruction: flush()
}
