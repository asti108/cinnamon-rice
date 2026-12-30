pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Bluetooth headset: connected?, music or call quality. See bin/rice-headset.
Singleton {
    id: root
    property bool connected: false
    property string label: ""
    property string mode: ""          // music | call | off
    property bool canCall: false
    function set(m: string): void { proc.write(m + "\n"); }
    Process {
        id: proc
        running: true
        stdinEnabled: true
        command: ["/usr/bin/python3", Config.bin("rice-headset"), "watch"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const d = JSON.parse(line);
                    root.connected = d.connected; root.label = d.label; root.mode = d.mode; root.canCall = d.call;
                } catch (e) {}
            }
        }
        onExited: { root.connected = false; again.start(); }
    }
    Timer { id: again; interval: 5000; onTriggered: proc.running = true }
}
