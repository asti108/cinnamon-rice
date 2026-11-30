import QtQuick
import Quickshell
import qs
import qs.services

// Full-screen layer above all windows that takes keyboard focus while open.
// `name` must be unique; it becomes the X window title used to hand over focus.
PanelWindow {
    id: win
    property string name: "overlay"
    property bool shown: Shell.overlay === name
    property bool dim: true
    property int focusTries: 0
    readonly property var qwin: holder.Window.window
    default property alias content: holder.data
    signal overlayOpened()
    signal overlayClosed()

    screen: Quickshell.screens[0]
    visible: shown
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: true
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: win.dim ? Theme.scrim : "transparent"
        MouseArea { anchors.fill: parent; onClicked: Shell.close() }
    }
    Item {
        id: holder
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Shell.close()
    }

    function grabFocus() {
        if (!win.qwin || Shell.quiet) return;
        win.qwin.title = "rice-" + win.name;
        if (win.qwin.active) return;
        win.qwin.requestActivate();
        Shell.focusWindow("rice-" + win.name);
    }
    function setup() {
        if (!win.qwin) return;
        win.qwin.title = "rice-" + win.name;
        // override-redirect: stays above everything, fullscreen windows included
        if (!(win.qwin.flags & Qt.X11BypassWindowManagerHint))
            win.qwin.flags = win.qwin.flags | Qt.X11BypassWindowManagerHint;
    }
    Timer {
        id: focusTimer
        interval: 60
        onTriggered: {
            win.grabFocus();
            if (win.qwin && !win.qwin.active && win.shown && ++win.focusTries < 8) restart();
        }
    }
    onQwinChanged: setup()
    onShownChanged: if (shown) setup()
    onBackingWindowVisibleChanged: {
        if (backingWindowVisible) {
            win.setup();
            win.focusTries = 0;
            focusTimer.restart();
            win.overlayOpened();
        } else {
            win.overlayClosed();
            Shell.restoreFocus();
        }
    }
}
