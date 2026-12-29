import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.common
import qs.services
import qs.media
import qs.notes

// Dashboard (Super+A): clock & calendar, media and notes above all windows.
// Ctrl+Tab switches between media and notes, Esc closes.
Overlay {
    id: dash
    name: "dashboard"

    function focusPanel(which) {
        if (which === "media") media.forceActiveFocus();
        else notes.focusEditor();
    }

    onOverlayOpened: {
        const f = Shell.dashboardFocus;
        if (Shell.pendingNoteId) {
            const id = Shell.pendingNoteId;
            Shell.pendingNoteId = "";
            notes.openItem({ key: id, noteId: id, local: false, dirty: false });
            focusPanel("notes");
        } else if (f === "newnote") {
            notes.newNote();
        } else {
            focusPanel(f);
        }
        Shell.dashboardFocus = "notes";
    }
    onOverlayClosed: notes.closeEmpty()

    // window-level shortcuts: they win over text fields (Alt+N must not type an "n")
    Shortcut { sequences: ["Ctrl+Tab", "Ctrl+Backtab"]; enabled: dash.shown; onActivated: dash.focusPanel(media.activeFocus ? "notes" : "media") }
    Shortcut { sequence: "Alt+M"; enabled: dash.shown; onActivated: dash.focusPanel("media") }
    Shortcut { sequence: "Alt+N"; enabled: dash.shown; onActivated: dash.focusPanel("notes") }

    Item {
        anchors.fill: parent
        anchors.margins: 36
        anchors.topMargin: 48

        Keys.onEscapePressed: Shell.close()

        RowLayout {
            anchors.fill: parent
            spacing: 18

            // ---------------------------------------------------- left column
            ColumnLayout {
                Layout.preferredWidth: 300
                Layout.maximumWidth: 300
                Layout.fillHeight: true
                spacing: 18
                ClockCard { Layout.fillWidth: true; Layout.preferredHeight: 150; solid: true }
                CalendarCard { Layout.fillWidth: true; Layout.preferredHeight: 300; solid: true }
                QuickCard { Layout.fillWidth: true; Layout.fillHeight: true; solid: true }
            }

            MediaCard {
                id: media
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 3
                large: true
                solid: true
                prio: 2
                live: dash.visible
                MouseArea { anchors.fill: parent; z: -1 }
            }

            NotesCard {
                id: notes
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 4
                large: true
                solid: true
                MouseArea { anchors.fill: parent; z: -1 }
            }
        }
    }

    Txt {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        anchors.horizontalCenter: parent.horizontalCenter
        text: "Ctrl+Tab switch panel · Alt+M media · Alt+N notes · Esc close"
        color: Theme.fg4
        font.pixelSize: Theme.fontSmall
    }

    // ------------------------------------------------------------ cards
    component ClockCard: Card {
        SystemClock { id: sc; precision: SystemClock.Minutes }
        Column {
            anchors.centerIn: parent
            spacing: 4
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(sc.date, Config.use24h ? "HH:mm" : "h:mm AP")
                font.pixelSize: 54
                font.bold: true
                color: Theme.fg0
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(sc.date, "dddd, d MMMM yyyy")
                color: Theme.fg3
            }
        }
    }

    component QuickCard: Card {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10
            Txt { text: "System"; font.bold: true; color: Theme.fg0 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: Audio.available
                IconButton { icon: Audio.muted ? Icons.volOff : Icons.volHigh; size: 26; onClicked: Audio.toggleMute() }
                SeekBar { Layout.fillWidth: true; value: Audio.volume / 100; fill: Theme.blue; onSeek: f => Audio.setVolume(f * 100) }
                Txt { text: Audio.volume + "%"; color: Theme.fg3; font.pixelSize: Theme.fontSmall }
            }
            Txt { text: "Tiling · workspace " + (Wm.current + 1); color: Theme.fg3; font.pixelSize: Theme.fontSmall; visible: Wm.online }
            RowLayout {
                spacing: 6
                visible: Wm.online
                IconButton { icon: Icons.layoutTall; size: 30; active: Wm.layout === "tall" && !Wm.paused; onClicked: Wm.command("layout tall") }
                IconButton { icon: Icons.layoutGrid; size: 30; active: Wm.layout === "grid" && !Wm.paused; onClicked: Wm.command("layout grid") }
                IconButton { icon: Icons.layoutMono; size: 30; active: Wm.layout === "monocle" && !Wm.paused; onClicked: Wm.command("layout monocle") }
                IconButton { icon: Icons.pause; size: 30; active: Wm.paused; onClicked: Wm.command("pause") }
            }
            Item { Layout.fillHeight: true }
            RowLayout {
                spacing: 6
                IconButton { icon: Icons.keyboard; size: 30; onClicked: Shell.open("keys") }
                Txt { text: "Keybindings  (Super+/)"; color: Theme.fg4; font.pixelSize: Theme.fontSmall }
            }
        }
    }
}
