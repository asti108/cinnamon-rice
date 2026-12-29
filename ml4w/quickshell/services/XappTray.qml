pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Mint's own tray icons, see bin/rice-xapp-tray. Empty while a Cinnamon panel shows them.
Singleton {
    id: root
    property var items: []
    function press(id, button, x, y): void { proc.write("press " + id + " " + button + " " + Math.round(x) + " " + Math.round(y) + "\n"); }
    function scroll(id, delta): void { proc.write("scroll " + id + " " + delta + "\n"); }
    Process {
        id: proc
        running: true
        stdinEnabled: true
        command: ["/usr/bin/python3", Config.bin("rice-xapp-tray")]
        stdout: SplitParser { onRead: line => { try { root.items = JSON.parse(line); } catch (e) {} } }
        onExited: { root.items = []; again.start(); }
    }
    Timer { id: again; interval: 5000; onTriggered: proc.running = true }
}
