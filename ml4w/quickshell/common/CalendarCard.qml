import QtQuick
import QtQuick.Layouts
import Quickshell
import qs

Card {
    id: cal
    property date shown: new Date()
    readonly property int year: shown.getFullYear()
    readonly property int month: shown.getMonth()
    SystemClock { id: today; precision: SystemClock.Hours }
    function cells() {
        const first = new Date(year, month, 1);
        const offset = (first.getDay() + 6) % 7;      // Monday first
        const days = new Date(year, month + 1, 0).getDate();
        const out = [];
        for (let i = 0; i < 42; i++) {
            const d = new Date(year, month, 1 - offset + i);
            out.push({ day: d.getDate(), inMonth: d.getMonth() === month,
                       today: d.toDateString() === today.date.toDateString() });
        }
        return out;
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            IconButton { icon: Icons.chevLeft; size: 24; onClicked: cal.shown = new Date(cal.year, cal.month - 1, 1) }
            Txt {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: Qt.formatDate(cal.shown, "MMMM yyyy")
                font.bold: true
                MouseArea { anchors.fill: parent; onClicked: cal.shown = new Date() }
            }
            IconButton { icon: Icons.chevRight; size: 24; onClicked: cal.shown = new Date(cal.year, cal.month + 1, 1) }
        }
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            rowSpacing: 2
            columnSpacing: 2
            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                delegate: Txt {
                    required property string modelData
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Theme.fg4
                    font.pixelSize: Theme.fontSmall
                }
            }
            Repeater {
                model: cal.cells()
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 6
                    color: modelData.today ? Theme.accent : "transparent"
                    Txt {
                        anchors.centerIn: parent
                        text: modelData.day
                        color: modelData.today ? Theme.bg0 : modelData.inMonth ? Theme.fg : Theme.bg3
                        font.pixelSize: Theme.fontSmall + 1
                        font.bold: modelData.today
                    }
                }
            }
        }
    }
}
