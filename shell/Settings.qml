import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Column {
    id: controls
    readonly property var battery: UPower.displayDevice
    readonly property int seconds: (UPower.onBattery ? battery?.timeToEmpty : battery?.timeToFull) ?? 0
    readonly property string batteryText: {
        if (!battery?.isPresent) return "Plugged in"
        const percent = Math.round(battery.percentage * 100) + "%"
        const time = (seconds >= 3600 ? Math.floor(seconds / 3600) + "h " : "") + Math.floor(seconds / 60 % 60) + "m"
        if (seconds > 0) return percent + " · " + time + (UPower.onBattery ? " left" : " to full")
        return percent + (UPower.onBattery ? " · On battery" : " · Plugged in")
    }
    readonly property string profileName: PowerProfiles.profile === PowerProfile.PowerSaver ? "Power saver"
        : PowerProfiles.profile === PowerProfile.Performance ? "Performance" : "Balanced"
    function cycleProfile() {
        if (PowerProfiles.profile === PowerProfile.PowerSaver) PowerProfiles.profile = PowerProfile.Balanced
        else if (PowerProfiles.profile === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile)
            PowerProfiles.profile = PowerProfile.Performance
        else PowerProfiles.profile = PowerProfile.PowerSaver
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Process {
        id: reader
        property string message: ""
        onExited: (code, exitStatus) => {
            message = code === 3 ? "Reboot needed" : code === 2 ? "Card busy" : code ? "SD error" : ""
            panel.hardware.update()
        }
    }
    Item {
        width: parent.width; height: 56
        Text {
            anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
            font.family: panel.settings.mono; font.pixelSize: 15
            text: Qt.formatDateTime(clock.date, "HH:mm  ddd, d MMM")
            color: panel.paletteData.fg
        }
        Text {
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            font.family: panel.settings.mono; font.pixelSize: 15
            text: controls.batteryText
            color: panel.paletteData.fg
        }
    }
    Row {
        width: parent.width; height: 72
        ControlTile {
            height: parent.height
            icon: "󰓅"; title: controls.profileName; status: "↻"
            onActivated: controls.cycleProfile()
        }
        ControlTile {
            height: parent.height
            visible: panel.has("microsd")
            icon: "󰄀"
            title: reader.running ? "Working…" : reader.message || "microSD"
            active: panel.hardware.flags.includes("microsd")
            enabled: !reader.running && panel.hardware.brightness >= 0
            onActivated: reader.exec(panel.settings.commands.microsd.concat([active ? "off" : "on"]))
        }
    }
    SystemPanel { width: parent.width; height: parent.height - 128 }
}
