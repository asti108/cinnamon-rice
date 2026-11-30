pragma Singleton
import QtQuick
import Quickshell
import qs

// Which overlay is open, plus keyboard-focus handover for our own windows.
Singleton {
    id: root

    property string overlay: ""          // "" | launcher | dashboard | power | keys | video
    property string dashboardFocus: "notes"
    property string launcherText: ""
    property string pendingNoteId: ""    // note the dashboard should open next
    property bool desktopVisible: true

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

    function run(cmd: string): void {
        if (cmd.trim()) Quickshell.execDetached(["sh", "-c", cmd]);
    }
}
