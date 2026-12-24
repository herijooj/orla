import QtQuick

Column {
    id: levels
    readonly property var hw: panel.hardware
    Level {
        width: parent.width; height: panel.ui.control
        label: "󰃠"
        adjustable: levels.hw.brightness >= 0
        value: Math.max(0, levels.hw.brightness) / 100
        iconToggle: panel.has("autoBrightness")
        iconSelected: levels.hw.automatic
        iconAccessibleLabel: iconSelected ? "Disable auto-brightness" : "Enable auto-brightness"
        onMute: levels.hw.toggle("autoBrightness")
        onChanged: level => levels.hw.adjust(false, level * 100)
    }
    Level {
        width: parent.width; height: panel.ui.control
        label: levels.hw.audio?.muted ? "󰖁" : "󰕾"
        audio: true
        adjustable: !!levels.hw.audio
        value: levels.hw.audio?.volume ?? 0
        onMute: levels.hw.toggleMute()
        onChanged: level => levels.hw.adjust(true, level * 100)
    }
}
