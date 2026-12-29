pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Chooses which MPRIS player the widgets show and routes "smart" media keys
// (Super+P / Super+, / Super+.) to either that player or the built-in Player.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property string preferred: ""        // dbusName picked by the user
    property string lastPlaying: ""
    property bool exclusive: true        // starting one source pauses the others

    readonly property MprisPlayer active: {
        const ps = root.players;
        if (!ps || !ps.length) return null;
        for (const p of ps) if (p.dbusName === root.preferred) return p;
        for (const p of ps) if (p.isPlaying) return p;
        for (const p of ps) if (p.dbusName === root.lastPlaying) return p;
        return ps[0];
    }

    property real mprisActiveAt: 0       // last time any MPRIS player was playing

    // which source the smart controls act on: whatever played most recently
    readonly property bool localActive: Player.playing
        || (Player.hasMedia && !(root.active && root.active.isPlaying) && Player.lastActiveAt >= root.mprisActiveAt)

    function cycle(): void {
        const ps = root.players;
        if (!ps.length) return;
        let i = ps.indexOf(root.active);
        root.preferred = ps[(i + 1) % ps.length].dbusName;
    }
    function playPause(): void {
        if (root.localActive) Player.toggle();
        else if (root.active && root.active.canTogglePlaying) root.active.togglePlaying();
    }
    function next(): void {
        if (root.localActive) Player.next();
        else if (root.active && root.active.canGoNext) root.active.next();
    }
    function previous(): void {
        if (root.localActive) Player.prev();
        else if (root.active && root.active.canGoPrevious) root.active.previous();
    }

    function localStarted(): void {
        Player.lastActiveAt = Date.now();
        if (!root.exclusive) return;
        for (const p of root.players) if (p.isPlaying && p.canPause) p.pause();
    }

    function mprisStarted(p): void {
        root.lastPlaying = p.dbusName;
        root.mprisActiveAt = Date.now();
        if (root.preferred && root.preferred !== p.dbusName) root.preferred = "";
        if (root.exclusive && Player.playing) Player.pause();
    }

    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData
            function onIsPlayingChanged() { if (modelData.isPlaying) root.mprisStarted(modelData); }
            // a player that appears already playing (e.g. a video started in the browser)
            Component.onCompleted: if (modelData.isPlaying) root.mprisStarted(modelData)
        }
    }
    // keep the timestamp fresh while something plays, so "most recent" stays accurate
    Timer {
        interval: 5000
        repeat: true
        running: !!root.active && root.active.isPlaying
        onTriggered: root.mprisActiveAt = Date.now()
    }
}
