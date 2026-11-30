//@ pragma UseQApplication
//@ pragma IconTheme Mint-Y-Orange
//@ pragma AppId org.quickshell.rice
// cinnamon-rice: Quickshell desktop for Cinnamon (X11). Entry point.
import QtQuick
import Quickshell
import qs.bar
import qs.desktop
import qs.overlays
import qs.services

ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Bar {
                required property var modelData
                screen: modelData
            }
        }
    }
    DesktopLayer {}
    Launcher {}
    Dashboard {}
    PowerMenu {}
    Cheatsheet {}
    VideoFullscreen {}
    Ipc {}

    Component.onCompleted: Quickshell.inhibitReloadPopup()
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup(); }
    }
}
