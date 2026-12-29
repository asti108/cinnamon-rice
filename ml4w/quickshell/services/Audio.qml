pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Default output volume via pactl (works with PipeWire and PulseAudio). Event driven via `pactl subscribe`.
Singleton {
    id: root

    property int volume: 0          // percent
    property bool muted: false
    property bool available: false

    readonly property var cEnv: ({ "LC_ALL": "C", "LANG": "C" })

    function setVolume(p: int): void {
        const v = Math.max(0, Math.min(100, Math.round(p)));
        root.volume = v;
        Quickshell.execDetached({ command: ["pactl", "set-sink-volume", "@DEFAULT_SINK@", v + "%"], environment: root.cEnv });
    }
    function step(delta: int): void { setVolume(root.volume + delta); }
    function toggleMute(): void {
        root.muted = !root.muted;
        Quickshell.execDetached({ command: ["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"], environment: root.cEnv });
    }
    function refresh(): void { if (!query.running) query.running = true; else pendingRefresh = true; }
    property bool pendingRefresh: false

    Process {
        id: query
        command: ["sh", "-c", "pactl get-sink-volume @DEFAULT_SINK@ && pactl get-sink-mute @DEFAULT_SINK@"]
        environment: root.cEnv
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text;
                const m = /(\d+)%/.exec(t);
                if (m) { root.volume = parseInt(m[1]); root.available = true; }
                root.muted = /Mute:\s*yes/.test(t);
            }
        }
        onExited: (code, status) => {
            if (code !== 0) root.available = false;
            if (root.pendingRefresh) { root.pendingRefresh = false; running = true; }
        }
    }

    Process {
        id: subscribe
        command: ["pactl", "subscribe"]
        environment: root.cEnv
        running: true
        stdout: SplitParser {
            onRead: line => { if (/sink|server/.test(line)) debounce.restart(); }
        }
        onExited: restartSub.start()
    }
    Timer { id: debounce; interval: 80; onTriggered: root.refresh() }
    Timer { id: restartSub; interval: 3000; onTriggered: { subscribe.running = true; root.refresh(); } }

    Component.onCompleted: refresh()
}
