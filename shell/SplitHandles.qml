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
    readonly property var handles: Geometry.grips(lines)
    readonly property int unit: panel.compact ? 44 : 68
    readonly property int slots: panel.workspaceCount + (panel.settings.dynamicWorkspaces ? 1 : 0)
    property int opened: -1
    property double moving: 0
    property var pending: null
    // Ignore focus changes when the menu takes keyboard focus, but never
    // apply a gesture to a replacement window or a renumbered workspace.
    readonly property string stamp: JSON.stringify([ws?.num, slots, ws?.windows.map(w => w.id), lines.map(d =>
        [d.parentId, d.id, d.other, d.axis, d.x, d.y, d.width, d.height, d.before, d.after])])
    // Stevia's exclusive zone changes geometry without changing the layout.
    // Keep action menus alive for keyboard show/hide; only topology changes
    // should cancel an open menu or gesture.
    readonly property string topologyStamp: JSON.stringify([ws?.num, slots, ws?.windows.map(w => w.id), lines.map(d =>
        [d.parentId, d.id, d.other, d.axis])])
    onTopologyStampChanged: close()
    function close() { opened = -1; moving = 0; pending = null }
    function equalize(d) {
        const delta = Math.round((d.after - d.before) / 2)
        if (delta) queue(resizeCommand(d, delta))
        else close()
    }
    function resizeCommand(d, delta) {
        return "[con_id=" + d.id + "] resize " + (delta > 0 ? "grow " : "shrink ")
            + (d.axis === "x" ? "right " : "down ") + Math.abs(delta) + " px"
    }
    function swapCommand(d) { return "[con_id=" + d.id + "] swap container with con_id " + d.other }
    // Save the pre-drag ratio before entering fullscreen. Only a gesture
    // initiated here creates a return handle, never an app's own fullscreen.
    property var edges: ({})
    property var expansionRequest: null
    readonly property string edge: edges[tree.expandedId] ?? ""
    function expandAt(d, side) {
        const id = side > 0 ? d.leftBranch : d.rightBranch
        const edge = d.axis === "x" ? (side > 0 ? "right" : "left") : (side > 0 ? "bottom" : "top")
        const dimension = d.axis === "x" ? "width" : "height"
        queue("[con_id=" + d.id + "] resize set " + dimension + " " + Math.round(d.before)
            + " px; [con_id=" + id + "] fullscreen enable", 0, { id, edge })
    }
    function queue(command, target = 0, expansion = null) {
        pending = { stamp, topology: topologyStamp, command, target, id: moving, expansion }
        timeout.restart()
        tree.refresh()
    }
    Connections {
        target: splits.tree
        function onWorkspacesChanged() {
            const request = splits.expansionRequest
            if (request && splits.tree.expandedId === request.id) {
                const next = Object.assign({}, splits.edges)
                next[request.id] = request.edge
                splits.edges = next
                splits.expansionRequest = null
                expansionTimeout.stop()
            }
            for (const id of Object.keys(splits.edges)) {
                if (!splits.tree.workspaces.some(row => row.fullscreenId === Number(id))) {
                    const next = Object.assign({}, splits.edges)
                    delete next[id]
                    splits.edges = next
                }
            }
            Qt.callLater(splits.commit)
        }
    }
    function commit() {
        if (!pending || tree.pending) return
        const edit = pending
        close()
        if (!lines.length) return
        if (edit.expansion) {
            // The final live resize can still be in flight; topology, not pixels, must match.
            if (topologyStamp !== edit.topology || ws.windows.length !== 2) return
            expansionRequest = edit.expansion
            expansionTimeout.restart()
        } else if (stamp !== edit.stamp) return
        if (edit.target) panel.run("workspace", ["send", String(edit.target), String(edit.id)], true)
        else panel.sway(edit.command)
        settle.restart()
    }
    Timer { id: timeout; interval: 1000; onTriggered: splits.pending = null }
    Timer { id: expansionTimeout; interval: 5000; onTriggered: splits.expansionRequest = null }
    Timer { id: settle; interval: 150; onTriggered: splits.tree.refresh() }

    property PanelWindow returnHandle: PanelWindow {
        id: restore
        screen: panel.screen
        visible: !!splits.edge && !panel.revealed && !panel.oskVisible
        readonly property bool horizontal: splits.edge === "left" || splits.edge === "right"
        readonly property int sign: splits.edge === "left" || splits.edge === "top" ? 1 : -1
        anchors {
            left: splits.edge === "left"; right: splits.edge === "right"
            top: splits.edge === "top"; bottom: splits.edge === "bottom"
        }
        implicitWidth: horizontal ? 26 : 56
        implicitHeight: horizontal ? 56 : 26
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        Rectangle {
            width: 40; height: 40; radius: 20
            x: (restore.horizontal ? (restore.sign > 0 ? 0 : parent.width) : parent.width / 2) - 20
            y: (restore.horizontal ? parent.height / 2 : (restore.sign > 0 ? 0 : parent.height)) - 20
            readonly property bool ready: pull.pressed && pull.distance >= 28
            color: ready ? "white" : "black"
            border.color: ready ? "black" : "white"; border.width: 2
        }
        MouseArea {
            id: pull
            anchors.fill: parent
            preventStealing: true
            property real start: 0
            property real startX: 0
            property real startY: 0
            readonly property real distance: ((restore.horizontal ? mouseX : mouseY) - start) * restore.sign
            property double windowId: 0
            onPressed: mouse => {
                start = restore.horizontal ? mouse.x : mouse.y
                startX = mouse.x; startY = mouse.y
                windowId = splits.tree.expandedId
            }
            onReleased: mouse => {
                const distance = ((restore.horizontal ? mouse.x : mouse.y) - start) * restore.sign
                const tap = Math.hypot(mouse.x - startX, mouse.y - startY) < 8
                if ((distance >= 28 || tap) && windowId === splits.tree.expandedId && splits.edge)
                    panel.restoreLayout()
            }
            Accessible.role: Accessible.Button
            Accessible.name: "Tap or pull inward to restore the split"
            Accessible.onPressAction: panel.restoreLayout()
        }
    }

    Instantiator {
        model: splits.handles.length
        delegate: PanelWindow {
            id: layer
            required property int index
            readonly property var d: splits.handles[index] ?? null
            readonly property bool across: d?.axis === "x"
            readonly property bool expanded: splits.opened === index
            readonly property real cx: d ? d.x + d.width / 2 - screen.x : 0
            readonly property real cy: d ? d.y + d.height / 2 - screen.y : 0
            readonly property int u: splits.unit
            screen: panel.screen
            anchors { left: true; right: true; top: true; bottom: true }
            exclusiveZone: 0
            // This stretched layer tracks Sway's usable area. Stevia can
            // report visibility before Sway commits the new tile sizes.
            // Coalesce configure events from all handles into one snapshot.
            onWidthChanged: settle.restart()
            onHeightChanged: settle.restart()
            color: "transparent"
            visible: !!d && (splits.opened < 0 || expanded)
            WlrLayershell.layer: WlrLayer.Overlay
            // Touch menus must not take keyboard focus: Stevia hides its
            // OSK when another layer takes it. Desktop menus keep Escape.
            WlrLayershell.keyboardFocus: expanded && !panel.virtualInput ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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
                cursorShape: layer.d?.inner ? Qt.SizeAllCursor : layer.across ? Qt.SplitHCursor : Qt.SplitVCursor
                property point origin
                property int delta: 0
                property int innerDelta: 0
                property string start: ""
                property bool dragging: false
                property bool choosing: false
                property real travel: 0
                property int choice: 0
                property int edgeSide: 0
                readonly property int reach: layer.u + (panel.compact ? 16 : 44)
                readonly property string rotateCommand: initial && !initial.inner
                    ? Geometry.splitCommand(initial, layer.across ? "y" : "x") : ""
                property var initial: null
                property int sent: 0
                property int innerSent: 0
                readonly property string identity: JSON.stringify([splits.ws?.num,
                    [layer.d, layer.d?.inner].map(d => [d?.parentId, d?.id, d?.other, d?.axis])])
                onIdentityChanged: if (start) reset()
                // Keep pointer coordinates relative to the surface, even as Sway
                // reports new geometry and the input region follows the split.
                function position(mouse) {
                    return mapToItem(parent, mouse.x, mouse.y)
                }
                function flush() {
                    if (!dragging || start !== identity) return
                    const commands = []
                    if (sent !== delta) commands.push(splits.resizeCommand(initial, delta - sent))
                    if (initial.inner && innerSent !== innerDelta)
                        commands.push(splits.resizeCommand(initial.inner, innerDelta - innerSent))
                    if (!commands.length) return
                    panel.sway(commands.join("; "))
                    sent = delta; innerSent = innerDelta
                    settle.restart()
                }
                // Send the first motion immediately. Coalesce subsequent pointer
                // events to one resize per frame, stopping when motion pauses.
                Timer {
                    id: frame
                    interval: 16
                    onTriggered: {
                        if (grip.sent === grip.delta && grip.innerSent === grip.innerDelta) return
                        grip.flush()
                        if (grip.dragging) restart()
                    }
                }
                function reset() {
                    frame.stop(); start = ""; dragging = false; delta = 0; sent = 0; initial = null
                    innerDelta = 0; innerSent = 0; choosing = false; travel = 0; choice = 0; edgeSide = 0
                }
                onPressed: mouse => {
                    reset()
                    if (mouse.button === Qt.RightButton) { splits.opened = layer.index; return }
                    initial = layer.d
                    start = identity
                    origin = position(mouse)
                    splits.tree.refresh()
                }
                function snapped(d, diff) {
                    if (!diff) return 0
                    const total = d.before + d.after
                    let size = d.before + diff
                    for (const fraction of [0.25, 1/3, 0.5, 2/3, 0.75])
                        if (Math.abs(size - total * fraction) < 9) size = total * fraction
                    return Math.round(Math.max(48, Math.min(total - 48, size)) - d.before)
                }
                onPositionChanged: mouse => {
                    if (!pressed || start !== identity || !initial) return
                    const p = position(mouse)
                    const main = layer.across ? p.x - origin.x : p.y - origin.y
                    const cross = layer.across ? p.y - origin.y : p.x - origin.x
                    if (!dragging) {
                        if (Math.hypot(main, cross) < (panel.compact ? 6 : 10)) return
                        // Favor resizing on diagonals. Junctions need both axes.
                        choosing = !initial.inner && Math.abs(cross) > 1.5 * Math.abs(main)
                        dragging = true
                    }
                    if (choosing) {
                        const along = layer.across ? p.y - layer.cy : p.x - layer.cx
                        const off = layer.across ? p.x - layer.cx : p.y - layer.cy
                        travel = Math.max(-reach, Math.min(reach, along))
                        choice = Math.abs(off) > layer.u || Math.abs(along) < reach - layer.u / 2
                            ? 0 : along > 0 ? 1 : rotateCommand ? -1 : 0
                        return
                    }
                    if (!initial.inner && initial.pair && initial.leftTile && initial.rightTile && splits.ws.windows.length === 2) {
                        const pos = layer.across ? p.x : p.y
                        const length = layer.across ? layer.width : layer.height
                        edgeSide = pos <= 36 ? -1 : pos >= length - 36 ? 1 : 0
                    }
                    delta = snapped(initial, main)
                    innerDelta = initial.inner ? snapped(initial.inner, cross) : 0
                    if (!frame.running) {
                        flush()
                        frame.start()
                    }
                }
                onCanceled: reset()
                onReleased: mouse => {
                    const tap = !dragging && initial && start === identity && contains(Qt.point(mouse.x, mouse.y))
                    if (initial && start === identity && edgeSide) splits.expandAt(initial, edgeSide)
                    else if (choice < 0 && rotateCommand) splits.queue(rotateCommand)
                    else if (choice > 0 && layer.d) splits.equalize(layer.d)
                    else if (dragging && !choosing) {
                        flush()
                        splits.tree.refresh()
                    }
                    reset()
                    if (tap) splits.opened = layer.index
                }
                Accessible.role: Accessible.Button
                Accessible.name: layer.d?.inner ? "Resize three tiles in two directions; tap for layout controls"
                    : "Resize split; tap for layout controls"
                Accessible.onPressAction: splits.opened = layer.index
            }
            Canvas {
                id: dot
                visible: !layer.expanded
                width: panel.compact ? (grip.dragging ? 16 : 12) : (grip.dragging ? 36 : 28)
                height: width
                readonly property real offset: grip.dragging && grip.initial && layer.d
                    ? grip.initial.before + grip.delta - layer.d.before : 0
                readonly property real innerOffset: grip.choosing ? grip.travel : grip.dragging && grip.initial?.inner && layer.d?.inner
                    ? grip.initial.inner.before + grip.innerDelta - layer.d.inner.before : 0
                x: Math.round(layer.cx - width/2 + (layer.across ? offset : innerOffset))
                y: Math.round(layer.cy - height/2 + (layer.across ? innerOffset : offset))
                readonly property int junction: !layer.d?.inner ? 0
                    : (layer.d.loneFirst ? 1 : 2) + (layer.d.inner.firstFocused ? 2 : 0)
                onJunctionChanged: requestPaint()
                onWidthChanged: requestPaint()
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
                    const radius = r-2*rim-0.7
                    if (!junction) {
                        c.beginPath(); c.arc(r, r, radius, angle, angle + Math.PI); c.fill()
                        return
                    }
                    const split = layer.d
                    const loneFirst = split.loneFirst
                    const loneFocused = first === loneFirst
                    const loneAngle = (vertical ? -Math.PI/2 : 0) + (loneFirst ? Math.PI : 0)
                    const crossAngle = vertical ? (loneFirst ? 0 : Math.PI) : (loneFirst ? Math.PI/2 : -Math.PI/2)
                    const innerFirst = split.inner.firstFocused
                    const quarter = crossAngle - ((innerFirst === (vertical === loneFirst)) ? Math.PI/2 : 0)
                    const start = loneFocused ? loneAngle : quarter
                    c.beginPath(); c.moveTo(r, r)
                    c.arc(r, r, radius, start, start + (loneFocused ? Math.PI : Math.PI/2)); c.fill()
                    // Mark the third sector even when it shares the dark fill.
                    c.strokeStyle = "#888888"; c.lineWidth = 0.8
                    c.beginPath()
                    for (const edge of [loneAngle, loneAngle + Math.PI, crossAngle]) {
                        c.moveTo(r, r); c.lineTo(r + radius*Math.cos(edge), r + radius*Math.sin(edge))
                    }
                    c.stroke()
                }
            }
            component DragTarget: Rectangle {
                id: option
                required property int direction
                required property var divider
                readonly property bool selected: grip.choice === direction
                visible: grip.choosing && (direction > 0 || !!grip.rotateCommand)
                width: divider.u; height: width
                x: Math.round(divider.cx - width / 2 + (divider.across ? 0 : direction * grip.reach))
                y: Math.round(divider.cy - height / 2 + (divider.across ? direction * grip.reach : 0))
                color: selected ? panel.paletteData.fg : panel.paletteData.bg
                border.color: panel.paletteData.fg
                Text {
                    anchors.centerIn: parent
                    text: option.direction < 0 ? "↻" : "="
                    font.family: panel.settings.mono
                    font.pixelSize: panel.compact ? 22 : 30
                    color: option.selected ? panel.paletteData.bg : panel.paletteData.fg
                }
            }
            DragTarget { direction: -1; divider: layer }
            DragTarget { direction: 1; divider: layer }
            Rectangle {
                visible: grip.dragging && !grip.choosing
                x: Math.max(0, Math.min(parent.width - width, dot.x + (dot.width - width) / 2))
                y: dot.y >= height + 12 ? dot.y - height - 12 : dot.y + dot.height + 12
                color: panel.paletteData.bg
                border.color: panel.paletteData.fg
                width: grip.edgeSide ? height : ratio.implicitWidth + 24
                height: panel.compact ? 32 : 42
                Text {
                    id: ratio
                    anchors.centerIn: parent
                    readonly property int percent: grip.initial ? Math.round(100 * (grip.initial.before + grip.delta) / (grip.initial.before + grip.initial.after)) : 0
                    readonly property int innerPercent: grip.initial?.inner ? Math.round(100 *
                        (grip.initial.inner.before + grip.innerDelta) / (grip.initial.inner.before + grip.initial.inner.after)) : 0
                    font.pixelSize: grip.edgeSide ? (panel.compact ? 22 : 28) : (panel.compact ? 14 : 18)
                    text: grip.edgeSide ? "󰊓"
                        : grip.initial?.inner ? (layer.across ? "↔ " + percent + "%   ↕ " + innerPercent + "%"
                        : "↔ " + innerPercent + "%   ↕ " + percent + "%") : percent + "%  " + (100-percent) + "%"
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
                property bool useInner: false
                readonly property var split: useInner && layer.d?.inner ? layer.d.inner : layer.d
                readonly property bool horizontal: split?.axis === "x"
                readonly property int span: (layer.d?.inner ? 3 : 2) * step + splits.unit
                onVisibleChanged: if (!visible) useInner = false
                readonly property int step: splits.unit + (panel.compact ? 4 : 8)
                visible: layer.expanded && !splits.moving
                width: horizontal ? splits.unit : span
                height: horizontal ? span : splits.unit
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
                    label: controls.horizontal ? "⇄" : "⇅"; accessibleLabel: "Swap sides"
                    onActivated: splits.queue(splits.swapCommand(controls.split))
                }
                Action {
                    x: controls.horizontal ? 0 : 2*controls.step
                    y: controls.horizontal ? 2*controls.step : 0
                    label: "="; accessibleLabel: "Equalize split"
                    onActivated: splits.equalize(controls.split)
                }
                Action {
                    visible: !!layer.d?.inner
                    x: controls.horizontal ? 0 : 3*controls.step
                    y: controls.horizontal ? 3*controls.step : 0
                    label: controls.horizontal ? "↕" : "↔"
                    accessibleLabel: "Show controls for the other split"
                    onActivated: controls.useInner = !controls.useInner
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
