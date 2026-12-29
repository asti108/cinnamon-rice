import QtQuick
import Quickshell.Services.UPower
import qs
import qs.common

Item {
    readonly property var dev: UPower.displayDevice
    readonly property bool present: dev && dev.isLaptopBattery
    readonly property int pct: present ? Math.round(dev.percentage * 100) : 0
    readonly property bool charging: present && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged || dev.state === UPowerDeviceState.PendingCharge)
    visible: present
    implicitWidth: row.implicitWidth
    implicitHeight: 24
    Row {
        id: row
        spacing: 4
        anchors.verticalCenter: parent.verticalCenter
        Glyph {
            size: 16
            text: charging ? Icons.batteryCharging : pct <= 10 ? Icons.batteryAlert : Icons.batteryLevels[Math.max(0, Math.min(9, Math.floor((pct - 1) / 10)))]
            color: charging ? Theme.green : pct <= 15 ? Theme.red : pct <= 30 ? Theme.orange : Theme.green
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            text: pct + "%"
            color: Theme.fg2
            font.pixelSize: Theme.fontSmall + 1
        }
    }
}
