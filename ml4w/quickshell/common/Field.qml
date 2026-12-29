import QtQuick
import qs

// Single-line text input with placeholder and rounded background.
Rectangle {
    id: f
    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property string icon: ""
    property int fontSize: Theme.fontSize
    signal accepted()

    implicitHeight: 34
    radius: Theme.radiusSmall
    color: Theme.bg0h
    border.width: 1
    border.color: input.activeFocus ? Theme.accent : Theme.border

    Glyph {
        id: ic
        visible: f.icon !== ""
        text: f.icon
        size: 16
        color: Theme.fg4
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
    }
    TextInput {
        id: input
        anchors.left: ic.visible ? ic.right : parent.left
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.fg
        selectionColor: Theme.bg3
        selectedTextColor: Theme.fg0
        font.family: Theme.fontUi
        font.pixelSize: f.fontSize
        clip: true
        selectByMouse: true
        onAccepted: f.accepted()
        Txt {
            anchors.fill: parent
            text: f.placeholder
            color: Theme.bg4
            font.pixelSize: f.fontSize
            visible: !input.text && !input.preeditText
        }
    }
}
