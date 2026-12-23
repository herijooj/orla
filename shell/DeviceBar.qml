import QtQuick

Row {
    id: row
    readonly property var hw: panel.hardware
    readonly property var names: ["brightness", "volume", "wifi", "bluetooth", "rotation", "caffeine", "theme", "dnd", "night"]
    readonly property var controls: (panel.settings.bar?.center ?? names)
        .filter((name, i, list) => list.indexOf(name) === i && names.includes(name)
            && (names.indexOf(name) < 4 || panel.has(name)))
    readonly property int units: controls.length + Number(controls.includes("volume")) + Number(controls.includes("brightness"))
    readonly property int unit: Math.max(48, Math.min(56, Math.floor(panel.width / Math.max(1, units))))
    readonly property var icons: ({
        wifi: hw.wifiIcon,
        bluetooth: hw.connected ? "󰂱" : hw.adapter?.enabled ? "󰂯" : "󰂲",
        rotation: hw.flags.includes("rotation") ? "󰑾" : "↻",
        caffeine: "󰅶", theme: "󰔎", dnd: "󰂛", night: "󰖔"
    })
    readonly property var labels: ({
        wifi: hw.network ? "Wi-Fi, " + Math.round(hw.network.signalStrength * 100) + "%" : "Wi-Fi",
        bluetooth: "Bluetooth; hold to toggle", rotation: "Rotation lock", caffeine: "Keep awake",
        theme: "Switch theme", dnd: "Do not disturb", night: "Night light"
    })
    Repeater {
        model: row.controls
        delegate: Loader {
            id: slot
            required property string modelData
            readonly property bool level: modelData === "brightness" || modelData === "volume"
            height: 48; width: row.unit * (level ? 2 : 1)
            sourceComponent: level ? slider : toggle
            Component {
                id: slider
                LevelButton { volume: slot.modelData === "volume" }
            }
            Component {
                id: toggle
                Key {
                    readonly property string action: slot.modelData
                    label: row.icons[action]; size: 22
                    accessibleLabel: row.labels[action]
                    muted: (action === "wifi" && !row.hw.network) || (action === "bluetooth" && !row.hw.adapter?.enabled)
                    selected: action === "bluetooth" ? row.hw.connected : action === "theme" ? panel.lightTheme : row.hw.flags.includes(action)
                    onActivated: {
                        if (action === "wifi" || action === "bluetooth") {
                            const bt = action === "bluetooth"
                            if (panel.menu === "ConnectionsPanel" && panel.bluetoothTab === bt) panel.menu = ""
                            else { panel.bluetoothTab = bt; panel.menu = "ConnectionsPanel" }
                        } else row.hw.toggle(action)
                    }
                    onHeld: {
                        if (action === "bluetooth" && row.hw.adapter) row.hw.adapter.enabled = !row.hw.adapter.enabled
                        else if (action === "wifi") panel.run("wifi")
                    }
                }
            }
        }
    }
}
