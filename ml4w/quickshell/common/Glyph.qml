import QtQuick
import qs

// A Nerd Font icon.
Text {
    property int size: 16
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: size
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
