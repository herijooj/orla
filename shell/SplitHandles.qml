import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Wayland
import "SplitGeometry.js" as Geometry

Item {
    id: splits
    readonly property var tree: panel.workspaceTree
    readonly property var ws: tree.workspaces.find(row => row.active)
    readonly property var lines: ws && !panel.revealed && !panel.isFullscreen
        && ws.windows.length >= 2 && !ws.windows.some(w => w.floating || w.fullscreen)
        ? Geometry.dividers(tree.rawTree, ws.num, true) : []
    readonly property int unit: panel.compact ? 44 : 68
    readonly property int slots: panel.workspaceCount + (panel.settings.dynamicWorkspaces ? 1 : 0)
    property int opened: -1
    property double moving: 0
    property var pending: null
    // Ignore focus changes when the menu takes keyboard focus, but never
    // apply a gesture to a replacement window or a renumbered workspace.
    readonly property string stamp: JSON.stringify([ws?.num, slots, ws?.windows.map(w => w.id), lines.map(d =>
        [d.parentId, d.id, d.other, d.axis, d.x, d.y, d.width, d.height, d.before, d.after])])
    onStampChanged: close()
    function close() { opened = -1; moving = 0; pending = null }
    function resize(d, delta) {
        delta = Math.round(delta)
        if (!delta) { close(); return }
        queue(resizeCommand(d, delta))
    }
    function resizeCommand(d, delta) {
        return "[con_id=" + d.id + "] resize " + (delta > 0 ? "grow " : "shrink ")
            + (d.axis === "x" ? "right " : "down ") + Math.abs(delta) + " px"
    }
    function queue(command, target = 0) {
        pending = { stamp, command, target, id: moving }
        timeout.restart()
        tree.refresh()
    }
    Connections {
        target: splits.tree
        function onWorkspacesChanged() { Qt.callLater(splits.commit) }
    }
    function commit() {
        if (!pending || tree.pending) return
        const edit = pending
        close()
        if (stamp !== edit.stamp || !lines.length) return
        if (edit.target) panel.run("workspace", ["send", String(edit.target), String(edit.id)], true)
        else panel.sway(edit.command)
        settle.restart()
    }
    Timer { id: timeout; interval: 1000; onTriggered: splits.pending = null }
    Timer { id: settle; interval: 150; onTriggered: splits.tree.refresh() }

    Instantiator {
        model: splits.lines.length
        delegate: PanelWindow {
            id: layer
            required property int index
            readonly property var d: splits.lines[index] ?? null
            readonly property bool across: d?.axis === "x"
            readonly property bool expanded: splits.opened === index
            readonly property real cx: d ? d.x + d.width / 2 - screen.x : 0
            readonly property real cy: d ? d.y + d.height / 2 - screen.y : 0
            readonly property int u: splits.unit
            screen: panel.screen
            anchors { left: true; right: true; top: true; bottom: true }
            exclusiveZone: 0
            color: "transparent"
            visible: !!d && (splits.opened < 0 || expanded)
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: expanded ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: layer.expanded ? outside : grip }
            Shortcut { sequence: "Escape"; enabled: layer.expanded; onActivated: splits.close() }
            MouseArea {
                id: outside
                anchors.fill: parent
                visible: layer.expanded
                acceptedButtons: Qt.AllButtons
                onClicked: splits.close()
            }
            MouseArea {
                id: grip
                width: panel.compact ? 20 : 48; height: width
                x: Math.round(layer.cx - width / 2); y: Math.round(layer.cy - height / 2)
                visible: !layer.expanded
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: layer.across ? Qt.SplitHCursor : Qt.SplitVCursor
                property real origin: 0
                property int delta: 0
                property string start: ""
                property bool dragging: false
                property var initial: null
                property int sent: 0
                readonly property string identity: JSON.stringify([splits.ws?.num, layer.d?.parentId,
                    layer.d?.id, layer.d?.other, layer.d?.axis])
                onIdentityChanged: if (start) reset()
                // Keep pointer coordinates relative to the surface, even as Sway
                // reports new geometry and the input region follows the split.
                function position(mouse) {
                    const p = mapToItem(parent, mouse.x, mouse.y)
                    return layer.across ? p.x : p.y
                }
                function flush() {
                    if (!dragging || start !== identity || sent === delta) return
                    panel.sway(splits.resizeCommand(initial, delta - sent))
                    sent = delta
                    settle.restart()
                }
                Timer { id: frame; interval: 32; onTriggered: grip.flush() }
                function reset() {
                    frame.stop(); start = ""; dragging = false; delta = 0; sent = 0; initial = null
                }
                onPressed: mouse => {
                    reset()
                    if (mouse.button === Qt.RightButton) { splits.opened = layer.index; return }
                    initial = layer.d
                    start = identity
                    origin = position(mouse)
                    splits.tree.refresh()
                }
                onPressAndHold: if (!dragging && start === identity) {
                    reset(); splits.opened = layer.index
                }
                onDoubleClicked: {
                    reset()
                    if (layer.d) splits.resize(layer.d, (layer.d.after - layer.d.before) / 2)
                }
                onPositionChanged: mouse => {
                    if (!pressed || start !== identity || !initial) return
                    const diff = position(mouse) - origin
                    if (!dragging && Math.abs(diff) < 6) return
                    dragging = true
                    const d = initial
                    const total = d.before + d.after
                    let size = d.before + diff
                    for (const fraction of [0.25, 1/3, 0.5, 2/3, 0.75])
                        if (Math.abs(size - total * fraction) < 9) size = total * fraction
                    delta = Math.round(Math.max(48, Math.min(total - 48, size)) - d.before)
                    if (!frame.running) frame.start()
                }
                onCanceled: reset()
                onReleased: {
                    flush()
                    if (dragging) splits.tree.refresh()
                    reset()
                }
                Accessible.role: Accessible.Button
                Accessible.name: "Resize split; hold for layout controls"
                Accessible.onPressAction: splits.opened = layer.index
            }
            Canvas {
                id: dot
                visible: !layer.expanded
                width: panel.compact ? (grip.dragging ? 16 : 12) : (grip.dragging ? 36 : 28)
                height: width
                readonly property real offset: grip.dragging && grip.initial && layer.d
                    ? grip.initial.before + grip.delta - layer.d.before : 0
                x: Math.round(layer.cx - width/2 + (layer.across ? offset : 0))
                y: Math.round(layer.cy - height/2 + (layer.across ? 0 : offset))
                readonly property bool first: !!layer.d?.firstFocused
                readonly property bool vertical: layer.across
                onFirstChanged: requestPaint()
                onVerticalChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"), r = width / 2
                    c.clearRect(0, 0, width, height)
                    c.fillStyle = "black"
                    c.beginPath(); c.arc(r, r, r, 0, 2*Math.PI); c.fill()
                    // A double rim stays legible over both dark and light apps.
                    const rim = panel.compact ? 0.8 : 1.5
                    c.fillStyle = "white"
                    c.beginPath(); c.arc(r, r, r-rim, 0, 2*Math.PI); c.fill()
                    c.fillStyle = "black"
                    c.beginPath(); c.arc(r, r, r-2*rim, 0, 2*Math.PI); c.fill()
                    const angle = (vertical ? -Math.PI/2 : 0) + (first ? Math.PI : 0)
                    c.fillStyle = "white"
                    c.beginPath(); c.arc(r, r, r-2*rim-0.7, angle, angle + Math.PI); c.fill()
                }
            }
            Rectangle {
                visible: grip.dragging
                color: panel.paletteData.bg
                width: ratio.implicitWidth + 20; height: 32
                x: Math.max(0, Math.min(parent.width-width, dot.x + dot.width/2 - width/2))
                y: Math.max(0, dot.y - 44)
                Text {
                    id: ratio
                    anchors.centerIn: parent
                    readonly property int percent: grip.initial ? Math.round(100 * (grip.initial.before + grip.delta) / (grip.initial.before + grip.initial.after)) : 0
                    text: percent + "%  " + (100-percent) + "%"
                    font.family: panel.settings.mono; color: panel.paletteData.fg
                }
            }
            // Each leaf owns its actions, even when the chosen divider borders a group.
            Repeater {
                model: layer.expanded && !splits.moving ? splits.ws?.windows.length ?? 0 : 0
                TileActions {
                    required property int index
                    win: splits.ws?.windows[index] ?? null
                    unit: splits.unit
                    onMoveRequested: id => splits.moving = id
                    onEditRequested: command => splits.queue(command)
                }
            }
            Item {
                id: controls
                readonly property var split: layer.d
                readonly property bool horizontal: layer.across
                readonly property int step: splits.unit + (panel.compact ? 4 : 8)
                visible: layer.expanded && !splits.moving
                width: horizontal ? splits.unit : 2 * step + splits.unit
                height: horizontal ? 2 * step + splits.unit : splits.unit
                x: Math.round(Math.max(0, Math.min(parent.width-width, layer.cx-width/2)))
                y: Math.round(Math.max(0, Math.min(parent.height-height, layer.cy-height/2)))
                component Action: Key {
                    width: splits.unit; height: splits.unit; size: panel.compact ? 22 : 30
                    border.width: 1; border.color: panel.paletteData.inactive
                    color: inverted ? panel.paletteData.focused : panel.paletteData.bg
                }
                Action {
                    x: 0; y: 0
                    label: "↻"; accessibleLabel: "Rotate split"
                    visible: !!controls.split && (controls.split.pair || controls.split.leftLeaf || controls.split.rightLeaf)
                    onActivated: splits.queue(Geometry.splitCommand(controls.split, controls.horizontal ? "y" : "x"))
                }
                Action {
                    x: controls.horizontal ? 0 : controls.step
                    y: controls.horizontal ? controls.step : 0
                    label: layer.across ? "⇄" : "⇅"; accessibleLabel: "Swap sides"
                    onActivated: splits.queue("[con_id=" + layer.d.id + "] swap container with con_id " + layer.d.other)
                }
                Action {
                    x: controls.horizontal ? 0 : 2*controls.step
                    y: controls.horizontal ? 2*controls.step : 0
                    label: "="; accessibleLabel: "Equalize split"
                    onActivated: splits.resize(layer.d, (layer.d.after - layer.d.before)/2)
                }
            }
            Rectangle {
                visible: layer.expanded && !!splits.moving
                color: panel.paletteData.bg
                readonly property var tile: splits.ws?.windows.find(w => w.id === splits.moving)?.rect
                width: Math.min(parent.width, splits.slots * layer.u); height: layer.u
                x: tile ? Math.round(Math.max(0, Math.min(parent.width-width, tile.x-panel.screen.x+(tile.width-width)/2))) : 0
                y: tile ? Math.round(Math.max(0, Math.min(parent.height-height, tile.y-panel.screen.y+(tile.height-height)/2))) : 0
                ListView {
                    anchors.fill: parent; clip: true; orientation: ListView.Horizontal
                    model: parent.visible ? splits.slots : 0
                    delegate: Key {
                        required property int index
                        width: splits.unit; height: width
                        label: index === panel.workspaceCount ? "+" : String(index+1)
                        accessibleLabel: "Move to " + (label === "+" ? "new workspace" : "workspace " + label)
                        muted: index + 1 === splits.ws?.num; enabled: !muted
                        onActivated: splits.queue("", index+1)
                    }
                }
            }
        }
    }
}
