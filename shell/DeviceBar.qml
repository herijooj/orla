import QtQuick

Row {
    id: row
    readonly property var hw: panel.hardware
    readonly property var indicators: panel.settings.indicators ?? {}
    readonly property var names: ["brightness", "volume", "wifi", "bluetooth", "profile", "rotation", "caffeine", "theme", "dnd", "night"].concat(Object.keys(indicators))
    readonly property var defaults: names.filter(name => name !== "night" || !panel.has("theme"))
    readonly property var controls: (panel.settings.bar?.center ?? defaults)
        .filter((name, i, list) => list.indexOf(name) === i && names.includes(name)
            && (["brightness", "volume", "wifi", "bluetooth", "profile"].includes(name) || (name === "dnd" && panel.alerts) || panel.has(name)))
    required property int unit
    required property bool compact
    readonly property int normalUnits: controls.length + Number(controls.includes("volume")) + Number(controls.includes("brightness"))
    readonly property int units: compact ? controls.length : normalUnits
    readonly property bool combinedTheme: panel.has("night") && !controls.includes("night")
    readonly property var icons: ({
        wifi: hw.wifiIcon, profile: hw.profileIcon,
        bluetooth: hw.connected ? "󰂱" : hw.adapter?.enabled ? "󰂯" : "󰂲",
        rotation: hw.flags.includes("rotation") ? "󰑸" : "󰑵",
        caffeine: "󰅶", theme: "󱎖", dnd: "󰂛", night: "󰖔"
    })
    readonly property var labels: ({
        wifi: hw.network ? "Wi-Fi, " + Math.round(hw.network.signalStrength * 100) + "%" : "Wi-Fi",
        profile: hw.profileName + "; tap to cycle power profile",
        bluetooth: "Bluetooth; hold to toggle", rotation: hw.flags.includes("rotation") ? "Unlock rotation" : "Lock rotation", caffeine: "Keep awake",
        theme: combinedTheme ? "Switch theme; hold to " + (hw.flags.includes("night") ? "disable" : "enable") + " night light" : "Switch theme",
        dnd: panel.alerts ? "Do not disturb; hold for notifications" : "Do not disturb", night: "Night light"
    })
    Repeater {
        model: row.controls
        delegate: Loader {
            id: slot
            required property string modelData
            readonly property bool level: modelData === "brightness" || modelData === "volume"
            height: panel.rowHeight; width: row.unit * (level && !row.compact ? 2 : 1)
            sourceComponent: level ? slider : toggle
            Component {
                id: slider
                LevelButton { volume: slot.modelData === "volume" }
            }
            Component {
                id: toggle
                Key {
                    id: key
                    readonly property string action: slot.modelData
                    readonly property bool nightBadge: action === "theme" && row.combinedTheme && row.hw.flags.includes("night")
                    Text {
                        visible: key.nightBadge
                        anchors { top: parent.top; right: parent.right; topMargin: panel.compact ? 1 : 3; rightMargin: panel.compact ? 1 : 4 }
                        text: "󰖔"
                        font.family: panel.settings.mono; font.pixelSize: panel.compact ? 9 : panel.ui.type.body - 1
                        color: key.inverted ? panel.paletteData.bg : panel.paletteData.fg
                    }
                    label: row.icons[action] ?? row.indicators[action]?.icon ?? action
                    size: key.nightBadge && panel.compact ? 16 : panel.ui.type.symbol
                    accessibleLabel: row.labels[action] ?? row.indicators[action]?.label ?? action
                    muted: (action === "wifi" && !row.hw.network) || (action === "bluetooth" && !row.hw.adapter?.enabled)
                    selected: action === "dnd" && panel.alerts ? panel.alerts.dnd : action === "bluetooth" ? row.hw.connected : action === "theme" ? panel.lightTheme : row.hw.flags.includes(action)
                    onActivated: {
                        if (action === "dnd" && panel.alerts) panel.alerts.toggleDnd()
                        else if (action === "profile") row.hw.cycleProfile()
                        else if (action === "wifi" || action === "bluetooth") {
                            const bt = action === "bluetooth"
                            if (panel.menu === "ConnectionsPanel" && panel.bluetoothTab === bt) panel.menu = ""
                            else { panel.bluetoothTab = bt; panel.menu = "ConnectionsPanel" }
                        } else row.hw.toggle(action)
                    }
                    onHeld: {
                        if (action === "dnd" && panel.alerts) panel.toggle("History")
                        else if (action === "bluetooth" && row.hw.adapter) row.hw.adapter.enabled = !row.hw.adapter.enabled
                        else if (action === "wifi") panel.run("wifi")
                        else if (action === "theme" && row.combinedTheme) row.hw.toggle("night")
                    }
                }
            }
        }
    }
}
