pragma Singleton
import QtQuick
import Quickshell
import qs

// Which overlay is open, plus keyboard-focus handover for our own windows.
Singleton {
    id: root

    property string overlay: ""          // "" | launcher | dashboard | power | keys | video | wallpaper | carousel | calendar | settings
    property string dashboardFocus: "notes"
    property string launcherText: ""
    property string pendingNoteId: ""    // note the dashboard should open next
    property bool desktopVisible: true
    property bool barVisible: true
    property bool dockVisible: true

    property bool keepFocus: false       // set when an overlay closes because something new opens
    property bool quiet: false           // screenshot runs: overlays neither take nor hand back focus

    function toggle(name: string): void { root.overlay = root.overlay === name ? "" : name; }
    function open(name: string): void { root.overlay = name; }
    function close(): void { root.overlay = ""; }
    // close without giving focus back to the previous window (an app is being launched)
    function closeForLaunch(): void { root.keepFocus = true; root.overlay = ""; }

    // Overlays are override-redirect windows (so they also show above fullscreen apps);
    // the window manager does not focus those, so focus is set explicitly.
    function focusWindow(title: string): void {
        if (root.quiet) return;
        if (Wm.online) Wm.command("focus-title " + title);
        else Quickshell.execDetached(["xdotool", "search", "--name", "^" + title + "$", "windowfocus"]);
    }
    function restoreFocus(): void {
        if (root.keepFocus) { root.keepFocus = false; return; }
        if (root.quiet || root.overlay !== "" || !Wm.lastActiveId) return;
        Wm.command("activate-id " + Wm.lastActiveId);
    }

    // zenity dialogs would open underneath an overlay: step aside while a picker is open
    property string reopenAfterPicker: ""
    Connections {
        target: Player
        function onPickerStarted() {
            if (root.overlay !== "" && root.overlay !== "video") { root.reopenAfterPicker = root.overlay; root.keepFocus = true; root.overlay = ""; }
        }
        function onPickerFinished() {
            if (root.reopenAfterPicker) { root.overlay = root.reopenAfterPicker; root.reopenAfterPicker = ""; }
        }
    }

    // look of the desktop: bin/rice-style changes rice.json / palette.json, which reload live
    function style(...args): void {
        Quickshell.execDetached(["/usr/bin/python3", Config.bin("rice-style")].concat(args.map(String)));
    }

    // start an app (or one of its actions) the way the Cinnamon menu would
    function launch(entry, name): void {
        const cmd = Array.from(entry.command || []);
        if (!cmd.length) { entry.execute(); return; }
        Quickshell.execDetached([Config.bin("rice-launch"), name || entry.name || cmd[0]].concat(entry.runInTerminal ? [Config.terminal, "-e"] : [], cmd));
    }

    function run(cmd: string): void {
        if (cmd.trim()) Quickshell.execDetached(["sh", "-c", cmd]);
    }
}
