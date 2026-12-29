pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen brightness (Cinnamon's own power service), microphone level and night light.
// Read on demand - the settings sidebar calls refresh() when it opens.
Singleton {
    id: root
    property int brightness: -1          // percent, -1 = this screen cannot be dimmed
    property int mic: -1                 // percent, -1 = no microphone
    property bool micMuted: false
    property bool nightLight: false
    property bool nightLightAvailable: false

    readonly property var bus: ["gdbus", "call", "--session", "--timeout", "3", "--dest", "org.cinnamon.SettingsDaemon.Power",
        "--object-path", "/org/cinnamon/SettingsDaemon/Power", "--method"]
    readonly property string nl: "org.cinnamon.settings-daemon.plugins.color"

    property var sinks: []               // [{name, label}] sound outputs
    property string sink: ""

    function refresh(): void { b.running = true; m.running = true; n.running = true; o.running = true; }
    function setSink(name: string): void {
        root.sink = name;                 // apps that are playing move along
        Quickshell.execDetached(["sh", "-c", 'pactl set-default-sink "$1" && pactl list short sink-inputs | cut -f1 | while read -r i; do pactl move-sink-input "$i" "$1"; done', "sh", name]);
    }
    function setBrightness(p: int): void {
        root.brightness = Math.max(5, Math.min(100, p));      // never fully dark
        bWrite.start();
    }
    function setMic(p: int): void {
        root.mic = Math.max(0, Math.min(100, p));
        mWrite.start();
    }
    function toggleMic(): void {
        root.micMuted = !root.micMuted;
        Quickshell.execDetached(["pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle"]);
    }
    function toggleNight(): void {
        root.nightLight = !root.nightLight;
        Quickshell.execDetached(["gsettings", "set", root.nl, "night-light-enabled", String(root.nightLight)]);
    }

    // while a slider is dragged: at most ten writes a second, the last value always counts
    Timer { id: bWrite; interval: 100; onTriggered: Quickshell.execDetached(root.bus.concat(["org.cinnamon.SettingsDaemon.Power.Screen.SetPercentage", String(root.brightness)])) }
    Timer { id: mWrite; interval: 100; onTriggered: Quickshell.execDetached(["pactl", "set-source-volume", "@DEFAULT_SOURCE@", root.mic + "%"]) }

    Process {
        id: o
        command: ["sh", "-c", "pactl get-default-sink; pactl list sinks"]
        environment: ({ "LC_ALL": "C", "LANG": "C" })
        stdout: StdioCollector {
            onStreamFinished: {
                const list = [], names = text.split("\n");
                root.sink = (names[0] || "").trim();
                const re = /^\tName: (.+)\n(?:\t.*\n)*?\tDescription: (.+)$/gm;
                for (let r; (r = re.exec(text));) list.push({ name: r[1].trim(), label: r[2].trim() });
                root.sinks = list;
            }
        }
        stderr: StdioCollector {}
    }
    Process {
        id: b
        command: root.bus.concat(["org.cinnamon.SettingsDaemon.Power.Screen.GetPercentage"])
        stdout: StdioCollector { onStreamFinished: { const r = /(\d+),?\)/.exec(text); root.brightness = r && parseInt(r[1]) <= 100 ? parseInt(r[1]) : -1; } }
        stderr: StdioCollector {}
    }
    Process {
        id: m
        command: ["sh", "-c", "pactl get-source-volume @DEFAULT_SOURCE@ && pactl get-source-mute @DEFAULT_SOURCE@"]
        environment: ({ "LC_ALL": "C", "LANG": "C" })
        stdout: StdioCollector { onStreamFinished: { const r = /(\d+)%/.exec(text); root.mic = r ? parseInt(r[1]) : -1; root.micMuted = /Mute:\s*yes/.test(text); } }
        stderr: StdioCollector {}
    }
    Process {
        id: n
        command: ["gsettings", "get", root.nl, "night-light-enabled"]
        stdout: StdioCollector { onStreamFinished: { root.nightLightAvailable = /true|false/.test(text); root.nightLight = /true/.test(text); } }
        stderr: StdioCollector {}
    }
}
