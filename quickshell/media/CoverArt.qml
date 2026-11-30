import QtQuick
import Quickshell.Widgets
import qs
import qs.common

// Rounded album art with a fallback glyph.
ClippingRectangle {
    id: c
    property string source: ""
    property string fallback: ""
    radius: Theme.radiusSmall
    color: Theme.bg1
    Image {
        id: img
        anchors.fill: parent
        source: c.source
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize.width: 512
        sourceSize.height: 512
        visible: status === Image.Ready
    }
    Glyph {
        anchors.centerIn: parent
        visible: img.status !== Image.Ready
        text: c.fallback
        size: Math.round(Math.min(c.width, c.height) * 0.42)
        color: Theme.bg3
    }
}
