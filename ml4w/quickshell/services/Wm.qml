pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Live workspace / window state from the rice-wm daemon (bin/rice-wm) over its unix socket.
Singleton {
    id: root

    property int current: 0
    property int count: 4
    property var names: []
    property var occupied: []
    property var urgent: []
    property string title: ""
    property string appClass: ""
    property string layout: "tall"
    property bool paused: false
    property bool floating: false
    property int windows: 0
    property var titles: ({})            // window id -> title; apart from apps, so the dock is not rebuilt on every title change
    property var apps: []                // [{id, class, instance, desktop}] every normal window
    property int activeId: 0
    property int lastActiveId: 0         // last real app window that had focus (focus goes back there)
    property var workarea: []            // [x, y, w, h] of the current workspace (excludes bars/panels)
    readonly property bool online: sock.connected

    function command(line: string): void {
        if (sock.connected) {
            sock.write(line + "\n");
            sock.flush();
        } else {
            Quickshell.execDetached([Config.bin("rice-wm")].concat(line.split(" ")));
        }
    }

    function isOccupied(i: int): bool { return root.occupied.indexOf(i) !== -1; }
    function isUrgent(i: int): bool { return root.urgent.indexOf(i) !== -1; }

    function apply(line: string): void {
        let s;
        try { s = JSON.parse(line); } catch (e) { return; }
        if (!s || s.desktop === undefined) return;
        root.current = s.desktop;
        root.count = s.desktops;
        root.names = s.names || [];
        root.occupied = s.occupied || [];
        root.urgent = s.urgent || [];
        root.title = s.activeTitle || "";
        root.appClass = s.activeClass || "";
        root.layout = s.layout || "tall";
        root.paused = !!s.paused;
        root.floating = !!s.activeFloating;
        root.windows = s.windows || 0;
        if (JSON.stringify(s.apps || []) !== JSON.stringify(root.apps)) root.apps = s.apps || [];
        root.titles = s.titles || {};
        root.activeId = s.activeId || 0;
        if (root.activeId) root.lastActiveId = root.activeId;
        if (s.workarea && s.workarea.length === 4 && JSON.stringify(s.workarea) !== JSON.stringify(root.workarea)) root.workarea = s.workarea;
    }

    Socket {
        id: sock
        path: Config.runtimeDir + "/rice-ml4w-wm.sock"
        connected: true
        onConnectionStateChanged: {
            if (connected) {
                write("subscribe\n");
                flush();
            }
        }
        parser: SplitParser {
            onRead: data => root.apply(data)
        }
    }

    // reconnect while the daemon is not (yet) running
    Timer {
        interval: 2000
        repeat: true
        running: !sock.connected
        onTriggered: { sock.connected = false; sock.connected = true; }
    }
}
