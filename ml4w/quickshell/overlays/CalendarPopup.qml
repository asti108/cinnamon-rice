import QtQuick
import qs
import qs.common
import qs.services

// Super+Ctrl+C or a click on the clock: month view under the bar.
Overlay {
    id: pop
    name: "calendar"
    dim: false
    onOverlayOpened: { cal.shown = new Date(); cal.forceActiveFocus(); }
    CalendarCard {
        id: cal
        solid: true
        focus: true
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Theme.barHeight + Theme.barMargin + 8
        width: 320
        height: 310
        Keys.onPressed: e => {
            const d = ({ [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -12, [Qt.Key_Down]: 12 })[e.key];
            if (d) { cal.shown = new Date(cal.year, cal.month + d, 1); e.accepted = true; }
            else if (e.key === Qt.Key_Home) { cal.shown = new Date(); e.accepted = true; }
            else if (e.key === Qt.Key_Escape) { Shell.close(); e.accepted = true; }
        }
    }
}
