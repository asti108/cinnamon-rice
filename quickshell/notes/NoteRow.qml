import QtQuick
import qs
import qs.common

Rectangle {
    id: row
    required property var modelData
    property bool selected: false
    signal picked()

    height: 40
    radius: 6
    color: selected ? Theme.bg2 : (hov.hovered ? Theme.bg1 : "transparent")
    HoverHandler { id: hov }

    function ago(ms) {
        if (!ms) return "";
        const s = Math.max(0, (Date.now() - ms) / 1000);
        if (s < 60) return "now";
        if (s < 3600) return Math.floor(s / 60) + " min";
        if (s < 86400) return Math.floor(s / 3600) + " h";
        if (s < 86400 * 7) return Math.floor(s / 86400) + " d";
        return Qt.formatDate(new Date(ms), "d MMM");
    }

    Glyph {
        id: ic
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        size: 14
        text: row.modelData.dirty ? Icons.cloudSync : Icons.note
        color: row.modelData.dirty ? Theme.yellow : (row.selected ? Theme.accent : Theme.fg4)
    }
    Column {
        anchors.left: ic.right
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Txt {
            width: parent.width
            text: row.modelData.title || "Untitled"
            color: row.selected ? Theme.fg0 : Theme.fg2
            font.pixelSize: Theme.fontSmall + 1
            Private {}
        }
        Txt {
            width: parent.width
            text: (row.modelData.local ? "not in Trilium yet · " : "") + row.ago(row.modelData.when)
            color: Theme.bg4
            font.pixelSize: Theme.fontSmall - 1
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: row.picked()
    }
}
