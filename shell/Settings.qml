import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Item {
    id: controls
    readonly property var sink: Pipewire.defaultAudioSink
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
    property var flags: []
    property real brightness: 0
    readonly property bool autoBrightness: flags.includes("auto-brightness")
    function toggleFlag(action) {
        panel.run(action, [], true)
        refresh.restart()
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    PwObjectTracker { objects: controls.sink ? [controls.sink] : [] }
    Process {
        id: status
        command: panel.settings.commands.status
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                controls.flags = text.trim().split("\n")
                controls.brightness = (parseInt(controls.flags[0]) || 0) / 100
            }
        }
    }
    Process {
        id: reader
        property string message: ""
        onExited: (code, exitStatus) => {
            message = code === 3 ? "Reboot needed" : code === 2 ? "Card busy" : code ? "SD error" : ""
            refresh.restart()
        }
    }
    Timer { id: refresh; interval: 450; onTriggered: status.running = true }

    Item {
        id: summary
        width: parent.width; height: 48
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
    Level {
        id: light
        anchors.top: summary.bottom
        width: parent.width; height: panel.barHeight
        label: "󰃠"
        value: controls.brightness
        iconToggle: panel.has("autoBrightness")
        iconSelected: controls.autoBrightness
        iconAccessibleLabel: controls.autoBrightness ? "Disable auto-brightness" : "Enable auto-brightness"
        onMute: controls.toggleFlag("autoBrightness")
        onChanged: level => {
            controls.brightness = Math.max(0.05, level)
            if (controls.autoBrightness) panel.run("autoBrightness", [], true)
            panel.run("backlight", [Math.round(controls.brightness * 100) + "%"], true)
            refresh.restart()
        }
    }
    Level {
        id: volume
        anchors.top: light.bottom
        width: parent.width; height: panel.barHeight
        label: controls.sink?.audio?.muted ? "󰖁" : "󰕾"
        audio: true
        value: controls.sink?.audio?.volume ?? 0
        adjustable: !!controls.sink?.audio
        onMute: controls.sink.audio.muted = !controls.sink.audio.muted
        onChanged: level => { if (controls.sink?.audio) controls.sink.audio.volume = level }
    }
    Grid {
        id: tiles
        anchors { top: volume.bottom; bottom: parent.bottom }
        width: parent.width
        columns: 2
        rows: 5
        component Tile: ControlTile { height: parent.height / parent.rows }
        Tile { icon: "󰖩"; title: "Connections"; status: "›"; onActivated: panel.menu = "ConnectionsPanel" }
        Tile { icon: "󰓅"; title: controls.profileName; status: "↻"; onActivated: controls.cycleProfile() }
        Tile { visible: panel.has("caffeine"); icon: "󰅶"; title: "Caffeine"; active: controls.flags.includes("caffeine"); onActivated: controls.toggleFlag("caffeine") }
        Tile { visible: panel.has("dnd"); icon: "󰂛"; title: "DND"; active: controls.flags.includes("dnd"); onActivated: controls.toggleFlag("dnd") }
        Tile { visible: panel.has("rotation"); icon: "↻"; title: "Auto-rotate"; active: !controls.flags.includes("rotation"); onActivated: controls.toggleFlag("rotation") }
        Tile { visible: panel.has("night"); icon: "󰖔"; title: "Night light"; active: controls.flags.includes("night"); onActivated: controls.toggleFlag("night") }
        Tile { icon: "󰔎"; title: "Dark mode"; active: !panel.lightTheme; onActivated: panel.run("theme", [], true) }
        Tile {
            visible: panel.has("microsd")
            icon: "󰄀"
            title: reader.running ? "Working…" : reader.message || "microSD"
            active: controls.flags.includes("microsd")
            enabled: !reader.running && controls.flags.length > 0
            onActivated: reader.exec(panel.settings.commands.microsd.concat([active ? "off" : "on"]))
        }
        Tile { icon: "󰒓"; title: "System"; status: "›"; onActivated: panel.menu = "SystemPanel" }
    }
}
