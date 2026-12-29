pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Wallpaper list with thumbnails for the picker and the carousel. Read when one of them opens and
// dropped when it closes, so the pictures do not stay in memory.
Singleton {
    id: root
    property var list: []
    readonly property bool loading: lister.running
    property var incoming: []

    function load(): void { incoming = []; if (!lister.running) lister.running = true; }
    function release(): void { lister.running = false; flush.stop(); incoming = []; list = []; gc(); }

    Process {
        id: lister
        command: ["/usr/bin/python3", Config.bin("rice-style"), "list"]
        stdout: SplitParser {
            onRead: line => {
                try { root.incoming.push(JSON.parse(line)); } catch (e) { return; }
                if (!flush.running) flush.start();
            }
        }
        onExited: (code, status) => { if (code === 0 && root.incoming.length) { flush.stop(); root.list = root.incoming.slice(); } }
    }
    // thumbnails appear while the first scan is still making them
    Timer { id: flush; interval: 250; onTriggered: root.list = root.incoming.slice() }
}
