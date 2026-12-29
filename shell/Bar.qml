import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Item {
    id: toolbar
    readonly property bool stacked: devices.units * devices.unit > gap.width
    readonly property int rowHeight: panel.rowHeight
    readonly property real workspaceAspect: Math.max(0.8, Math.min(1.25,
        Math.max(1, panel.screen.width) / Math.max(1, panel.screen.height)))
    readonly property int workspaceFrameHeight: Math.round(Math.min(
        rowHeight - (panel.compact ? 14 : 20),
        (strip.unit - (panel.compact ? 14 : 20)) / workspaceAspect))
    readonly property int workspaceFrameWidth: Math.round(workspaceFrameHeight * workspaceAspect)
    implicitHeight: rowHeight * (stacked ? 2 : 1)
    DeviceBar {
        id: devices
        unit: strip.unit
        compact: strip.compact
        // Balance against the screen, not the asymmetric workspace and clock groups.
        readonly property int centerX: Math.round((toolbar.width - width) / 2)
        x: toolbar.stacked ? centerX : Math.max(gap.x, Math.min(centerX, gap.x + gap.width - width))
        y: toolbar.stacked ? toolbar.rowHeight : 0
    }
    Row {
    id: strip
    width: parent.width; height: toolbar.rowHeight
    // Stack readouts inside their buttons before sacrificing touch area.
    // Use the uncompressed count for the breakpoint to avoid a binding loop.
    readonly property bool lanEnabled: panel.has("lanmouseStatus") && panel.has("lanmouseToggle")
    readonly property int fixedUnits: lanEnabled ? 1 : 0
    // "+" only makes sense from a workspace that has windows: on an empty
    // workspace there is nothing to put on a new one, and the trailing
    // empty slot itself is the "new workspace" already.
    readonly property bool showPlus: (panel.settings.dynamicWorkspaces ?? false)
        && (panel.workspaceTree?.workspaces?.some(ws => ws.active && ws.windows.length > 0) ?? false)
    readonly property bool compact: width < toolbar.rowHeight * (panel.workspaceCount + (showPlus ? 1 : 0) + fixedUnits + 3 + devices.normalUnits)
    readonly property int clockUnits: compact ? 1 : (panel.compact ? 4 : 3)
    readonly property int controlUnits: fixedUnits + clockUnits
    readonly property int unit: Math.max(toolbar.rowHeight, Math.min(Math.round(toolbar.rowHeight * 7 / 6), Math.floor(width / (panel.workspaceCount + (showPlus ? 1 : 0) + devices.units + controlUnits))))
    readonly property int controlsWidth: controlUnits * unit
    property bool lanOn: false
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Process {
        id: lmStatus
        command: panel.settings.commands.lanmouseStatus ?? []
        running: strip.lanEnabled
        stdout: StdioCollector { onStreamFinished: strip.lanOn = text.trim() === "on" }
    }
    Timer { id: lmRefresh; interval: 800; onTriggered: lmStatus.running = true }
    Timer { interval: 15000; running: strip.lanEnabled; repeat: true; onTriggered: lmStatus.running = true }
    component Button: Key {
        width: strip.unit
        height: strip.height
        property string page: ""
        selected: page !== "" && panel.menu === page
        onActivated: if (page) panel.toggle(page)
    }
    ListView {
        id: spaces
        width: Math.max(0, Math.min(count * strip.unit, strip.width - strip.controlsWidth))
        height: strip.height
        orientation: ListView.Horizontal
        clip: true
        model: panel.workspaceCount
        currentIndex: panel.workspaceTree?.workspaces.findIndex(ws => ws.active) ?? -1
        delegate: Key {
            id: slot
            required property int index
            readonly property string position: String(index + 1)
            readonly property var ws: panel.workspaceTree?.workspaces[index]
            width: strip.unit
            height: strip.height
            label: ""
            accessibleLabel: "Workspace " + position
            selected: spaces.currentIndex === index
            onActivated: { panel.run("workspace", ["switch", position]); panel.showChrome() }
            onHeld: { panel.run("workspace", ["move", position]); panel.showChrome() }

            // Fit wide displays into a squarer frame, preserving split ratios on each axis.
            Rectangle {
                id: miniature
                readonly property var bounds: slot.ws?.rect ?? panel.screen
                readonly property real sourceWidth: bounds.width || panel.screen.width
                readonly property real sourceHeight: bounds.height || panel.screen.height
                readonly property real scaleX: width / sourceWidth
                readonly property real scaleY: height / sourceHeight
                readonly property color ink: slot.inverted ? panel.paletteData.bg : panel.paletteData.fg
                anchors.centerIn: parent
                height: toolbar.workspaceFrameHeight
                width: toolbar.workspaceFrameWidth
                color: "transparent"
                border.color: ink
                opacity: slot.ws?.windows.length || slot.selected ? 1 : 0.4
                clip: true
                Repeater {
                    model: slot.ws?.windows ?? []
                    Rectangle {
                        required property var modelData
                        readonly property var r: modelData?.rect ?? miniature.bounds
                        visible: !!modelData?.rect
                        readonly property real px: (r.x - miniature.bounds.x) * miniature.scaleX
                        readonly property real py: (r.y - miniature.bounds.y) * miniature.scaleY
                        x: Math.round(px)
                        y: Math.round(py)
                        width: Math.max(1, Math.round(px + r.width * miniature.scaleX) - x)
                        height: Math.max(1, Math.round(py + r.height * miniature.scaleY) - y)
                        border.color: miniature.ink
                        color: modelData?.focused ? miniature.ink : "transparent"
                    }
                }
            }
        }
    }
    Key {
        id: plusButton
        visible: strip.showPlus
        width: strip.unit; height: strip.height
        label: "+"
        size: panel.ui.type.symbol
        accessibleLabel: "New workspace"
        onActivated: { panel.run("workspace", ["switch", "end"]); panel.showChrome() }
        onHeld: { panel.run("workspace", ["move", "end"]); panel.showChrome() }
        Rectangle {
            id: plusFrame
            anchors.centerIn: parent
            width: toolbar.workspaceFrameWidth
            height: toolbar.workspaceFrameHeight
            color: "transparent"
            border.color: plusButton.inverted ? panel.paletteData.bg : panel.paletteData.fg
        }
    }
    Item { id: gap; width: Math.max(0, strip.width - spaces.width - (plusButton.visible ? plusButton.width : 0) - strip.controlsWidth); height: 1 }
    Button {
        label: "󰍹"; size: panel.ui.type.symbol
        visible: strip.lanEnabled
        selected: strip.lanOn
        accessibleLabel: "LAN Mouse: tap to toggle, hold to switch sides"
        onActivated: { panel.run("lanmouseToggle", [], true); lmRefresh.restart() }
        onHeld: panel.run("lanmouseCycle", [], true)
    }
    Button {
        page: "Settings"
        selected: ["Settings", "SystemPanel", "Guide", "Tools", "Power"].includes(panel.menu)
        width: strip.unit * strip.clockUnits
        readonly property var battery: UPower.displayDevice
        size: panel.compact ? 12 : (strip.compact ? panel.ui.type.secondary : panel.ui.type.body - 1)
        wrap: strip.compact
        readonly property string gauge: ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"][Math.round((battery?.percentage ?? 0) * 10)] ?? "󰂑"
        accessibleLabel: "Machine and session, " + label
        label: (battery?.isPresent ? (UPower.onBattery ? gauge : "󰂄") + (strip.compact ? "" : " ")
            + Math.round(battery.percentage * 100) + (strip.compact ? "%\n" : "%  ") : "")
            + Qt.formatTime(clock.date, "HH:mm")
    }
    }
}
