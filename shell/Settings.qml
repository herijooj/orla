import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Column {
    id: controls
    readonly property var battery: UPower.displayDevice
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging
    readonly property bool draining: battery?.state === UPowerDeviceState.Discharging
    readonly property int seconds: (draining ? battery?.timeToEmpty : charging ? battery?.timeToFull : 0) ?? 0
    readonly property real watts: Math.abs(battery?.changeRate ?? 0)
    property real average: 0
    function resetRate() { average = watts }
    Component.onCompleted: resetRate()
    onChargingChanged: resetRate()
    onDrainingChanged: resetRate()
    onWattsChanged: average = average > 0 && watts > 0 ? (average + watts) / 2 : watts
    readonly property string batteryText: {
        if (battery?.state === UPowerDeviceState.FullyCharged) return "Fully charged"
        if (seconds <= 0) return charging ? "Charging" : draining ? "On battery" : "Plugged in"
        const minutes = Math.ceil(seconds / 60)
        const time = (minutes >= 60 ? Math.floor(minutes / 60) + "h " : "") + minutes % 60 + "m"
        return time + (draining ? " remaining" : " until full")
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Process {
        id: reader
        property string message: ""
        onExited: (code, exitStatus) => {
            message = code === 3 ? "Reboot needed" : code === 2 ? "Card busy"
                : code === 4 ? "Try again" : code === 5 ? "Automount error" : code ? "SD error" : ""
            panel.hardware.update()
        }
    }
    Item {
        width: parent.width; height: panel.ui.control + (controls.battery?.isPresent ? 20 : 0)
        Key {
            id: more
            anchors.right: parent.right
            width: panel.ui.control; height: parent.height
            label: "•••"; accessibleLabel: "Utilities and controls"
            onActivated: panel.menu = "SystemPanel"
        }
        Text {
            anchors { left: parent.left; leftMargin: panel.ui.gap * 2; right: more.left; verticalCenter: parent.verticalCenter; verticalCenterOffset: estimate.visible ? -11 : 0 }
            font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
            elide: Text.ElideRight
            text: Qt.formatDate(clock.date, "dddd, d MMMM")
            color: panel.paletteData.fg
        }
        Text {
            id: estimate
            visible: !!controls.battery?.isPresent
            anchors { left: parent.left; leftMargin: panel.ui.gap * 2; verticalCenter: parent.verticalCenter; verticalCenterOffset: 11 }
            font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
            text: controls.batteryText + (controls.average > 0 && (controls.charging || controls.draining)
                ? "  " + (controls.charging ? "+" : "") + controls.average.toFixed(1) + " W" : "")
            color: panel.paletteData.fg
        }
    }
    Row {
        id: switches
        readonly property bool showProfile: !(panel.settings.bar?.center ?? ["profile"]).includes("profile")
        readonly property bool showCard: panel.has("microsd")
        readonly property real tileWidth: width / (showProfile && showCard ? 2 : 1)
        width: parent.width; height: showProfile || showCard ? (panel.compact ? 64 : 72) : 0
        ControlTile {
            visible: switches.showProfile
            width: switches.tileWidth; height: parent.height
            icon: panel.hardware.profileIcon; title: panel.hardware.profileName; status: "↻"
            Accessible.name: "Cycle power profile, " + title
            onActivated: panel.hardware.cycleProfile()
        }
        ControlTile {
            width: switches.tileWidth; height: parent.height
            visible: switches.showCard
            icon: "󰄀"
            title: reader.running ? "Working…" : reader.message || "microSD"
            active: panel.hardware.flags.includes("microsd")
            enabled: !reader.running && panel.hardware.brightness >= 0
            onActivated: reader.exec(panel.settings.commands.microsd.concat([active ? "off" : "on"]))
        }
    }
}
