import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.I3
import Quickshell.Services.UPower

Item {
    id: toolbar
    readonly property bool stacked: devices.units * devices.unit > gap.width
    readonly property int rowHeight: panel.rowHeight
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
    readonly property int fixedUnits: (lanEnabled ? 6 : 5) - (panel.virtualInput ? 0 : 2) // includes overview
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
    property bool keyboardDisabled: false
    Process {
        id: keyboardMode
        command: panel.settings.commands.keyboardMode ?? []
        running: panel.virtualInput
        stdout: StdioCollector { onStreamFinished: strip.keyboardDisabled = text.trim() === "disabled" }
    }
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
    Button { label: "󰍉"; page: "Overview"; size: panel.ui.type.symbol; accessibleLabel: "Open windows" }
    ListView {
        id: spaces
        width: Math.max(0, Math.min(count * strip.unit, strip.width - strip.controlsWidth))
        height: strip.height
        orientation: ListView.Horizontal
        clip: true
        model: panel.workspaceCount
        currentIndex: (I3.focusedWorkspace?.num ?? 1) - 1
        delegate: Key {
            required property int index
            width: strip.unit
            height: strip.height
            label: String(index + 1)
            selected: spaces.currentIndex === index
            muted: !I3.workspaces.values.some(ws => ws.num === index + 1)
            onActivated: { panel.run("workspace", ["switch", label]); panel.showChrome() }
            onHeld: { panel.run("workspace", ["move", label]); panel.showChrome() }
        }
    }
    Key {
        id: plusButton
        visible: strip.showPlus
        width: strip.unit; height: strip.height
        label: "+"
        accessibleLabel: "New workspace"
        onActivated: { panel.run("workspace", ["switch", "end"]); panel.showChrome() }
        onHeld: { panel.run("workspace", ["move", "end"]); panel.showChrome() }
    }
    Item { id: gap; width: Math.max(0, strip.width - spaces.width - (plusButton.visible ? plusButton.width : 0) - strip.controlsWidth); height: 1 }
    Button {
        visible: panel.virtualInput
        label: "󰟸"; page: "Touchpad"; size: panel.ui.type.symbol
        selected: panel.menu === "Touchpad" || panel.menu === "Keys"
        accessibleLabel: "Touchpad; hold for editing keys"
        onHeld: panel.toggle("Keys")
    }
    Button {
        label: "󰍹"; size: panel.ui.type.symbol
        visible: strip.lanEnabled
        selected: strip.lanOn
        accessibleLabel: "LAN Mouse: tap to toggle, hold to switch sides"
        onActivated: { panel.run("lanmouseToggle", [], true); lmRefresh.restart() }
        onHeld: panel.run("lanmouseCycle", [], true)
    }
    Button {
        visible: panel.virtualInput
        label: strip.keyboardDisabled ? "󰌐" : "󰌌"; size: panel.ui.type.glyph
        selected: panel.oskVisible
        accessibleLabel: (panel.oskVisible ? "Hide" : "Show") + " keyboard; hold to "
            + (strip.keyboardDisabled ? "enable" : "disable") + " automatic opening"
        onActivated: panel.run("toggleKeyboard", [], true)
        onHeld: if (!keyboardMode.running) keyboardMode.exec(panel.settings.commands.keyboardMode.concat(["toggle"]))
    }
    Button {
        id: arrangeButton
        label: "󰕰"; size: panel.ui.type.glyph - 1
        page: "Arrange"
        selected: panel.menu === "Arrange" || panel.menu === "Windows"
        accessibleLabel: "Arrange windows"
    }
    Button {
        id: expandButton
        label: panel.isFullscreen ? "󰊔" : "󰊓"
        size: panel.ui.type.glyph - 1
        selected: panel.isFullscreen
        muted: !panel.hasWindow
        accessibleLabel: panel.isFullscreen ? "Restore layout" : "Expand focused window"
        onActivated: if (panel.hasWindow) panel.toggleExpand()
    }
    Button {
        page: "Settings"
        selected: ["Settings", "Guide", "Tools", "Power"].includes(panel.menu)
        width: strip.unit * strip.clockUnits
        readonly property var battery: UPower.displayDevice
        size: panel.compact ? 12 : (strip.compact ? panel.ui.type.secondary : panel.ui.type.body - 1)
        wrap: strip.compact
        label: (battery?.isPresent ? (UPower.onBattery ? "󰁾" : "󰂄") + (strip.compact ? "" : " ")
            + Math.round(battery.percentage * 100) + (strip.compact ? "%\n" : "%  ") : "")
            + Qt.formatTime(clock.date, "HH:mm")
    }
    }
}
