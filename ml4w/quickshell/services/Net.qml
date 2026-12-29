pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Network status from NetworkManager via nmcli (event driven through `nmcli monitor`).
Singleton {
    id: root

    property string kind: "none"     // wifi | ethernet | none
    property string name: ""
    property int signal: 0
    property bool available: true

    readonly property var cEnv: ({ "LC_ALL": "C", "LANG": "C" })

    // nmcli -t escapes ':' and '\' with a backslash
    function splitTerse(line: string): var {
        const out = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (c === "\\" && i + 1 < line.length) { cur += line[++i]; continue; }
            if (c === ":") { out.push(cur); cur = ""; continue; }
            cur += c;
        }
        out.push(cur);
        return out;
    }

    function refresh(): void { if (!query.running) query.running = true; }

    Process {
        id: query
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION device status; echo '--wifi--'; nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no 2>/dev/null"]
        environment: root.cEnv
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("--wifi--");
                let kind = "none", name = "";
                for (const line of (parts[0] || "").split("\n")) {
                    if (!line) continue;
                    const f = root.splitTerse(line);
                    if (f[1] !== "connected") continue;
                    if (f[0] === "ethernet" && kind !== "ethernet") { kind = "ethernet"; name = f[2]; }
                    else if (f[0] === "wifi" && kind === "none") { kind = "wifi"; name = f[2]; }
                }
                let sig = 0;
                for (const line of (parts[1] || "").split("\n")) {
                    const f = root.splitTerse(line);
                    if (f[0] === "*") sig = parseInt(f[1]) || 0;
                }
                root.kind = kind;
                root.name = name;
                root.signal = sig;
            }
        }
        onExited: (code, status) => { if (code === 127) root.available = false; }
    }

    Process {
        id: monitor
        command: ["nmcli", "monitor"]
        environment: root.cEnv
        running: root.available
        stdout: SplitParser { onRead: line => debounce.restart() }
        onExited: (code, status) => { if (code === 127) root.available = false; else restartMon.start(); }
    }
    Timer { id: debounce; interval: 400; onTriggered: root.refresh() }
    Timer { id: restartMon; interval: 5000; onTriggered: monitor.running = root.available }
    // wifi signal strength drifts without events
    Timer { interval: 30000; repeat: true; running: root.kind === "wifi"; onTriggered: root.refresh() }

    Component.onCompleted: refresh()
}
