import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Column {
    id: controls
    readonly property var battery: UPower.displayDevice
    readonly property int seconds: (UPower.onBattery ? battery?.timeToEmpty : battery?.timeToFull) ?? 0
    readonly property string batteryText: {
        if (!battery?.isPresent || seconds <= 0) return ""
        const minutes = Math.ceil(seconds / 60)
        const time = (minutes >= 60 ? Math.floor(minutes / 60) + "h " : "") + minutes % 60 + "m"
        return time + (UPower.onBattery ? " left" : " to full")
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
        width: parent.width; height: panel.ui.control
        Text {
            anchors { left: parent.left; leftMargin: panel.ui.gap * 2; right: estimate.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
            elide: Text.ElideRight
            text: Qt.formatDate(clock.date, "ddd, d MMM")
            color: panel.paletteData.fg
        }
        Text {
            id: estimate
            anchors { right: parent.right; rightMargin: panel.ui.gap * 2; verticalCenter: parent.verticalCenter }
            font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
            text: controls.batteryText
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
    SystemPanel { width: parent.width; height: parent.height - ui.control - switches.height }
}
