pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../lib/md.js" as Md

// Trilium ETAPI client with an offline queue.
//  * Notes written on the desktop go to a "Desktop inbox" note (label #riceInbox) and carry #riceNote.
//  * Every edit is kept as a local draft first (~/.local/state/rice/notes.json) and pushed when
//    Trilium is reachable, so nothing typed is ever lost. Once a note is in Trilium its text is
//    no longer kept on disk here.
//  * Before overwriting a note the current content hash (blobId) is compared with the one the edit
//    started from; if the note changed in Trilium meanwhile, a copy is created instead.
//  * Notes not written by this widget (or edited in Trilium's rich editor) are read-only here.
Singleton {
    id: root

    readonly property string url: Config.triliumUrl
    property string token: ""
    readonly property bool configured: url !== "" && token !== ""
    property string status: "unconfigured"    // unconfigured | connecting | online | offline | auth | error
    property string lastError: ""
    property string inboxId: ""
    property var notes: []                     // [{ noteId, title, utcDateModified, blobId }]
    property var drafts: ({})                  // key -> { key, noteId, title, text, baseBlobId, dirty, updatedAt }
    property bool syncing: false
    property bool stateLoaded: false
    property int revision: 0                   // bumps whenever drafts/notes change (for bindings)
    readonly property int pending: { revision; return Object.keys(drafts).filter(k => drafts[k].dirty).length; }

    signal rekeyed(string oldKey, string newKey)
    signal conflictCopy(string title)
    signal deleted(string noteId)

    // ------------------------------------------------------------------ HTTP
    property var inflight: []
    function request(method, path, body, ctype, cb) {
        if (!root.configured) { cb(0, null, ""); return; }
        const x = new XMLHttpRequest();
        const entry = { x: x, t: Date.now(), done: false };
        x.onreadystatechange = function () {
            if (x.readyState !== XMLHttpRequest.DONE || entry.done) return;
            entry.done = true;
            root.inflight = root.inflight.filter(e => e !== entry);
            let json = null;
            try { json = x.responseText ? JSON.parse(x.responseText) : null; } catch (e) { json = null; }
            if (x.status === 401) { root.status = "auth"; root.lastError = "Trilium rejected the ETAPI token"; }
            else if (x.status === 0) { if (root.status !== "auth") root.status = "offline"; }
            else if (root.status === "offline" || root.status === "connecting") root.status = "online";
            cb(x.status, json, x.responseText);
        };
        x.open(method, root.url + "/etapi" + path);
        x.setRequestHeader("Authorization", root.token);
        if (body !== undefined && body !== null) {
            x.setRequestHeader("Content-Type", ctype || "application/json");
            x.send(typeof body === "string" ? body : JSON.stringify(body));
        } else {
            x.send();
        }
        root.inflight = root.inflight.concat([entry]);
    }
    Timer {   // abort requests that hang (e.g. laptop away from the tailnet)
        interval: 1000
        repeat: true
        running: root.inflight.length > 0
        onTriggered: {
            const now = Date.now();
            for (const e of root.inflight) if (!e.done && now - e.t > 15000) e.x.abort();
        }
    }
    function q(s) { return encodeURIComponent(s); }

    // ------------------------------------------------------------------ connection
    property bool connectBusy: false
    function connect() {
        if (!root.configured) { root.status = "unconfigured"; return; }
        if (root.connectBusy) return;
        root.connectBusy = true;
        root.inboxVerified = false;
        root.status = "connecting";
        request("GET", "/app-info", null, null, function (st, j) {
            root.connectBusy = false;
            if (st === 200) { root.status = "online"; root.ensureInbox(function () { root.refresh(); root.sync(); }); }
            else if (st === 401) root.status = "auth";
            else if (st === 0) root.status = "offline";
            else { root.status = "error"; root.lastError = "Trilium answered HTTP " + st; }
        });
    }

    // Finds (or creates once) the inbox note. Concurrent callers wait for the same lookup,
    // so two inbox notes can never be created by racing requests.
    property bool inboxVerified: false
    property bool inboxBusy: false
    property var inboxWaiters: []
    function ensureInbox(cb) {
        if (root.inboxId && root.inboxVerified) { cb(); return; }
        root.inboxWaiters = root.inboxWaiters.concat([cb]);
        if (root.inboxBusy) return;
        root.inboxBusy = true;
        const finish = function (ok) {
            const waiters = root.inboxWaiters;
            root.inboxWaiters = [];
            root.inboxBusy = false;
            if (ok) { root.inboxVerified = true; root.saveState(); for (const f of waiters) f(); }
        };
        const search = function () {
            request("GET", "/notes?search=" + q("#riceInbox") + "&limit=1", null, null, function (st, j) {
                if (st !== 200) { finish(false); return; }
                if (j && j.results && j.results.length) { root.inboxId = j.results[0].noteId; finish(true); return; }
                const html = "<p>Notes written from the desktop widget (cinnamon-rice). They carry the <code>#riceNote</code> label, so you can move them anywhere in the tree.</p>";
                request("POST", "/create-note", { parentNoteId: "root", title: Config.triliumInboxTitle, type: "text", content: html }, null, function (st2, j2) {
                    if (st2 !== 201 || !j2 || !j2.note) { root.status = "error"; root.lastError = "Could not create the inbox note (HTTP " + st2 + ")"; finish(false); return; }
                    const id = j2.note.noteId;
                    root.inboxId = id;     // remember it even if labelling fails, so it is never created twice
                    root.saveState();
                    request("POST", "/attributes", { noteId: id, type: "label", name: "riceInbox", value: "", isInheritable: false }, null, function () {
                        finish(true);
                    });
                });
            });
        };
        if (root.inboxId) {
            request("GET", "/notes/" + root.inboxId, null, null, function (st) {
                if (st === 200) finish(true);
                else if (st === 404) { root.inboxId = ""; search(); }
                else finish(false);
            });
        } else {
            search();
        }
    }

    function refresh() {
        if (root.status !== "online") return;
        request("GET", "/notes?search=" + q("#riceNote") + "&orderBy=utcDateModified&orderDirection=desc&limit=100", null, null, function (st, j) {
            if (st === 200 && j && j.results) {
                root.notes = j.results.filter(n => !n.isProtected).map(n => ({ noteId: n.noteId, title: n.title, utcDateModified: n.utcDateModified, blobId: n.blobId }));
                root.revision++;
            }
        });
    }

    // ------------------------------------------------------------------ drafts (local first)
    function newKey() { return "local-" + Date.now().toString(36) + "-" + Math.floor(Math.random() * 1e6).toString(36); }

    function createDraft() {
        const k = newKey();
        const d = Object.assign({}, root.drafts);
        d[k] = { key: k, noteId: "", title: "", text: "", baseBlobId: "", dirty: false, updatedAt: Date.now() };
        root.drafts = d;
        root.revision++;
        return k;
    }

    function editDraft(key, title, text) {
        const cur = root.drafts[key];
        if (!cur) return;
        if (cur.title === title && cur.text === text) return;
        const d = Object.assign({}, root.drafts);
        d[key] = Object.assign({}, cur, { title: title, text: text, dirty: true, updatedAt: Date.now() });
        root.drafts = d;
        root.revision++;
        root.saveState();
        syncTimer.restart();
    }

    function discardDraft(key) {
        if (!root.drafts[key]) return;
        const d = Object.assign({}, root.drafts);
        delete d[key];
        root.drafts = d;
        root.revision++;
        root.saveState();
    }

    // Open an existing note. cb({ editable, key, title, text, html, protected, error })
    function open(noteId, cb) {
        const local = root.drafts[noteId];
        if (local && local.dirty) { cb({ editable: true, key: noteId, title: local.title, text: local.text }); return; }
        request("GET", "/notes/" + noteId, null, null, function (st, note) {
            if (st !== 200 || !note) { cb({ error: st === 0 ? "Trilium is offline" : "Could not load note (HTTP " + st + ")" }); return; }
            if (note.isProtected) { cb({ editable: false, protected: true, title: note.title, html: "" }); return; }
            request("GET", "/notes/" + noteId + "/content", null, null, function (st2, j, body) {
                if (st2 !== 200) { cb({ error: "Could not load content (HTTP " + st2 + ")" }); return; }
                if (note.type !== "text") { cb({ editable: false, title: note.title, html: "<pre>" + Md.esc(String(body || "")) + "</pre>", noteId: noteId }); return; }
                let text = Md.editableText(body);
                const labels = (note.attributes || []).filter(a => a.type === "label").map(a => a.name);
                if (labels.indexOf("riceNote") === -1) text = null;     // only our own notes are editable
                if (text === null) { cb({ editable: false, title: note.title, html: Md.viewerHtml(body), noteId: noteId }); return; }
                const d = Object.assign({}, root.drafts);
                d[noteId] = { key: noteId, noteId: noteId, title: note.title, text: text, baseBlobId: note.blobId, dirty: false, updatedAt: Date.now() };
                root.drafts = d;
                root.revision++;
                cb({ editable: true, key: noteId, title: note.title, text: text });
            });
        });
    }

    function search(query, cb) {
        request("GET", "/notes?search=" + q(query) + "&limit=30", null, null, function (st, j) {
            if (st === 200 && j && j.results) cb(j.results.map(n => ({ noteId: n.noteId, title: n.isProtected ? "[protected] " + n.title : n.title, utcDateModified: n.utcDateModified })));
            else cb(null);
        });
    }

    function remove(key) {
        const dr = root.drafts[key];
        const noteId = dr ? dr.noteId : key;
        root.discardDraft(key);
        if (!noteId) return;
        request("DELETE", "/notes/" + noteId, null, null, function (st) {
            root.deleted(noteId);
            root.refresh();
        });
    }

    // The Trilium desktop app (Flatpak or native) when it shows the same notes, else the web version
    function openExternal(noteId) {
        Quickshell.execDetached([Config.bin("rice-ml4w"), "trilium-open", noteId || root.inboxId || ""]);
    }

    // Quick capture from the launcher ("n buy milk")
    function quickNote(text) {
        const k = createDraft();
        editDraft(k, Md.deriveTitle(text), text);
        sync();
        return k;
    }

    // ------------------------------------------------------------------ sync
    Timer { id: syncTimer; interval: 2500; onTriggered: root.sync() }
    Timer { interval: 60000; repeat: true; running: root.configured; onTriggered: { if (root.status !== "online") root.connect(); else { root.refresh(); root.sync(); } } }

    function sync() {
        if (root.syncing || !root.configured) return;
        if (root.status !== "online") { root.connect(); return; }
        const keys = Object.keys(root.drafts).filter(k => root.drafts[k].dirty).sort((a, b) => root.drafts[a].updatedAt - root.drafts[b].updatedAt);
        if (!keys.length) return;
        root.syncing = true;
        root.pushOne(keys[0], function (ok) {
            root.syncing = false;
            if (ok) Qt.callLater(root.sync);
        });
    }

    function finishPush(key, snapshot, noteId, cb) {
        // re-read the note so we know the new content hash
        request("GET", "/notes/" + noteId, null, null, function (st, note) {
            const blob = (st === 200 && note) ? note.blobId : "";
            const d = Object.assign({}, root.drafts);
            const cur = d[key];
            if (!cur) { cb(true); return; }
            const still = cur.title === snapshot.title && cur.text === snapshot.text;
            delete d[key];
            d[noteId] = Object.assign({}, cur, { key: noteId, noteId: noteId, baseBlobId: blob, dirty: !still });
            root.drafts = d;
            root.revision++;
            if (key !== noteId) root.rekeyed(key, noteId);
            root.saveState();
            root.refresh();
            cb(true);
        });
    }

    function createRemote(key, snap, titleSuffix, cb) {
        root.ensureInbox(function () {
            const title = (snap.title || Md.deriveTitle(snap.text) || "Note") + (titleSuffix || "");
            request("POST", "/create-note", { parentNoteId: root.inboxId, title: title, type: "text", content: Md.toHtml(snap.text) }, null, function (st, j) {
                if (st !== 201 || !j || !j.note) { root.lastError = "Create failed (HTTP " + st + ")"; cb(false); return; }
                const id = j.note.noteId;
                request("POST", "/attributes", { noteId: id, type: "label", name: "riceNote", value: "", isInheritable: false }, null, function () {
                    if (titleSuffix) {
                        const d = Object.assign({}, root.drafts);
                        if (d[key]) d[key] = Object.assign({}, d[key], { title: title });
                        root.drafts = d;
                        snap = { title: title, text: snap.text };
                        root.conflictCopy(title);
                    }
                    root.finishPush(key, snap, id, cb);
                });
            });
        });
    }

    function pushOne(key, cb) {
        const dr = root.drafts[key];
        if (!dr) { cb(true); return; }
        const snap = { title: dr.title, text: dr.text };
        if (!snap.text.trim() && !snap.title.trim()) {
            // never push empty notes; an emptied existing note stays as it is in Trilium
            const d = Object.assign({}, root.drafts);
            d[key] = Object.assign({}, dr, { dirty: false });
            root.drafts = d;
            root.revision++;
            cb(true);
            return;
        }
        if (!dr.noteId) { root.createRemote(key, snap, "", cb); return; }
        request("GET", "/notes/" + dr.noteId, null, null, function (st, note) {
            if (st === 0) { cb(false); return; }
            if (st === 404) { root.createRemote(key, snap, " (restored)", cb); return; }
            if (st !== 200 || !note) { root.lastError = "Load failed (HTTP " + st + ")"; cb(false); return; }
            if (dr.baseBlobId && note.blobId !== dr.baseBlobId) { root.createRemote(key, snap, " (desktop copy)", cb); return; }
            const titleWanted = snap.title || Md.deriveTitle(snap.text) || note.title;
            const putContent = function () {
                request("PUT", "/notes/" + dr.noteId + "/content", Md.toHtml(snap.text), "text/plain", function (st3) {
                    if (st3 !== 204 && st3 !== 200) { root.lastError = "Save failed (HTTP " + st3 + ")"; cb(false); return; }
                    root.finishPush(key, snap, dr.noteId, cb);
                });
            };
            if (titleWanted !== note.title) {
                request("PATCH", "/notes/" + dr.noteId, { title: titleWanted }, null, function (st2) {
                    if (st2 !== 200) { root.lastError = "Rename failed (HTTP " + st2 + ")"; cb(false); return; }
                    putContent();
                });
            } else {
                putContent();
            }
        });
    }

    // ------------------------------------------------------------------ state file
    function saveState() { if (root.stateLoaded) saveTimer.restart(); }
    Timer {
        id: saveTimer
        interval: 400
        // only what has not reached Trilium yet is written to disk; synced notes live in Trilium only
        onTriggered: {
            const pending = {};
            for (const k of Object.keys(root.drafts)) if (root.drafts[k].dirty) pending[k] = root.drafts[k];
            stateFile.setText(JSON.stringify({ version: 2, inboxId: root.inboxId, drafts: pending }));
        }
    }
    FileView {
        id: stateFile
        path: Config.sharedStateDir + "/notes.json"
        printErrors: false
        onLoaded: {
            try {
                const s = JSON.parse(text());
                root.inboxId = s.inboxId || "";
                root.drafts = s.drafts || {};
            } catch (e) { console.warn("notes.json unreadable, starting empty:", e); }
            root.stateLoaded = true;
            root.revision++;
        }
        onLoadFailed: { root.stateLoaded = true; }
    }
    FileView {
        id: tokenFile
        path: Config.sharedConfigDir + "/trilium.token"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { root.token = text().trim(); root.connect(); }
        onLoadFailed: { root.token = ""; root.status = "unconfigured"; }
    }
    onUrlChanged: connect()
}
