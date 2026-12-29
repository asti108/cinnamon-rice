//@ pragma UseQApplication
//@ pragma IconTheme Mint-Y-Aqua
//@ pragma AppId org.quickshell.rice-ml4w
// cinnamon-rice, ML4W style: Quickshell desktop for Cinnamon (X11). Entry point.
import QtQuick
import Quickshell
import qs.bar
import qs.common
import qs.desktop
import qs.dock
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
    Dock {}
    Launcher {}
    Dashboard {}
    OnDemand { name: "power"; PowerMenu {} }
    OnDemand { name: "keys"; Cheatsheet {} }
    VideoFullscreen {}
    OnDemand { name: "wallpaper"; WallpaperPicker {} }
    OnDemand { name: "carousel"; WallpaperCarousel {} }
    OnDemand { name: "calendar"; CalendarPopup {} }
    OnDemand { name: "settings"; SettingsPanel {} }
    Ipc {}

    Component.onCompleted: Quickshell.inhibitReloadPopup()
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup(); }
    }
}
