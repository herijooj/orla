pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "ArrangeGeometry.js" as Geometry

Item {
    id: arrange

    readonly property var tree: panel.workspaceTree
    readonly property var active: tree.workspaces.find(ws => ws.active)
    readonly property var workspace: findWorkspace(tree.rawTree, active?.num)
    readonly property var bounds: active?.rect ?? Qt.rect(0, 0, 0, 0)
    readonly property var windows: active?.windows ?? []
    readonly property bool fullscreen: windows.some(win => win.fullscreen)
    readonly property string layoutStamp: workspace ? JSON.stringify(geometryOf(workspace)) : ""
    readonly property var dividers: workspace && !fullscreen && !panel.isFullscreen
        ? Geometry.dividers(tree.rawTree, active.num) : []
    readonly property real factor: bounds.width > 0 && bounds.height > 0
        ? Math.max(0, Math.min(preview.width / bounds.width, preview.height / bounds.height)) : 0
    readonly property bool busy: queued !== null || followup.running
    property var queued: null
    property double selectedId: 0
    property var gesture: null
    property string mode: ""
    property int delta: 0
    property int drop: 0
    property string edge: ""
    // Sway's directional move can cross outputs. Offer it only on one screen.
    readonly property bool allowEdges: (tree.rawTree?.nodes ?? []).filter(n => n.type === "output" && n.name !== "__i3").length === 1
        && windows.filter(win => !win.floating).length > 1 && canvas.width >= 240 && canvas.height >= 240
    function edgeAt(point) {
        if (!allowEdges || !canvas.contains(point)) return ""
        const distances = [point.x, point.y, canvas.width - point.x, canvas.height - point.y]
        // The corners are gaps between the four arrows, not drop targets.
        const hits = distances.filter(distance => distance < 48)
        return hits.length === 1 ? ["left", "up", "right", "down"][distances.indexOf(hits[0])] : ""
    }
    property double swapId: 0
    property point pointer: Qt.point(0, 0)

    function findWorkspace(node, num) {
        if (!node || !num) return null
        if (node.type === "workspace" && node.num === num) return node
        for (const child of node.nodes ?? []) {
            const match = findWorkspace(child, num)
            if (match) return match
        }
        return null
    }
    function geometryOf(node) {
        const r = node.rect
        return [node.id, node.layout, node.fullscreen_mode, r?.x, r?.y, r?.width, r?.height,
            (node.nodes ?? []).map(geometryOf), (node.floating_nodes ?? []).map(geometryOf)]
    }
    function usableId(id) { return Number.isSafeInteger(id) && id > 0 }
    function canMove(win, node = workspace) {
        if (!win || win.floating || win.fullscreen || fullscreen || panel.isFullscreen || !usableId(win.id)) return false
        function tiledLeaf(branch) {
            if (!branch || branch.fullscreen_mode && branch.type !== "workspace") return false
            const nodes = branch.nodes ?? []
            if (branch.id === win.id) return branch.type === "con" && nodes.length === 0
            return (branch.layout === "splith" || branch.layout === "splitv") && nodes.some(tiledLeaf)
        }
        return tiledLeaf(node)
    }
    function title(win) { return win.title || win.appId || "Untitled" }
    function icon(win) {
        const name = DesktopEntries.heuristicLookup(win.appId || "")?.icon || win.appId || "application-x-executable"
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, "application-x-executable")
    }
    function stacking(win) {
        return (win.fullscreen ? 4 : win.floating ? 2 : 0) + (win.focused ? 1 : 0)
    }
    function area(rect) {
        return Qt.rect((rect.x - bounds.x) * factor, (rect.y - bounds.y) * factor,
            rect.width * factor, rect.height * factor)
    }
    function windowAt(point) {
        if (!canvas.contains(point)) return null
        let hit = null
        for (const win of windows) {
            const box = area(win.rect)
            if (point.x >= box.x && point.x < box.x + box.width && point.y >= box.y && point.y < box.y + box.height
                    && (!hit || stacking(win) >= stacking(hit))) hit = win
        }
        return hit
    }
    function sameDivider(a, b) {
        return !!b && a.id === b.id && a.axis === b.axis && a.x === b.x && a.y === b.y
            && a.width === b.width && a.height === b.height && a.before === b.before && a.after === b.after
    }
    function dividerAt(point) {
        let hit = null, nearest = 24
        for (const divider of dividers) {
            const box = area(divider)
            const vertical = divider.axis === "x"
            const offset = vertical ? point.y - box.y : point.x - box.x
            const span = vertical ? box.height : box.width
            const distance = Math.abs(vertical ? point.x - box.x : point.y - box.y)
            if (offset >= 0 && offset <= span && distance <= nearest) {
                hit = divider
                nearest = distance
            }
        }
        return hit
    }
    function begin(point) {
        if (busy || !workspace || factor <= 0) return
        const win = windowAt(point)
        const divider = win?.floating || win?.fullscreen ? null : dividerAt(point)
        gesture = { start: point, win, divider, stamp: layoutStamp, num: active.num }
        pointer = point
        tree.refresh()
    }
    function update(point) {
        if (!gesture) return
        pointer = point
        const dx = point.x - gesture.start.x, dy = point.y - gesture.start.y
        const d = gesture.divider, vertical = d?.axis === "x"
        const across = vertical ? dx : dy, along = vertical ? dy : dx
        if (!mode && dx * dx + dy * dy >= 12 * 12) {
            mode = d && (!canMove(gesture.win) || Math.abs(across) >= Math.abs(along)) ? "resize"
                : canMove(gesture.win) ? "move" : "ignore"
        }
        if (mode === "resize") {
            // Keep either neighbor from collapsing (Sway also enforces its own minimums).
            const min = vertical ? 100 : 60
            delta = Math.max(-Math.max(0, Math.floor(d.before - min)),
                Math.min(Math.max(0, Math.floor(d.after - min)), Math.round(across / factor)))
        } else if (mode === "move") {
            const at = canvas.mapToItem(targets, point.x, point.y)
            const target = targets.childAt(at.x, at.y)
            drop = target?.num !== gesture.num ? target?.num ?? 0 : 0
            const win = windowAt(point)
            edge = drop ? "" : edgeAt(point)
            swapId = !edge && !drop && win?.id !== gesture.win.id && canMove(win) ? win.id : 0
        }
    }
    function reset() {
        gesture = null
        mode = ""
        delta = 0
        drop = 0
        edge = ""
        swapId = 0
    }
    function finish(point) {
        if (!gesture) return
        update(point)
        const g = gesture, id = g.win?.id, d = g.divider
        const valid = g.num === active?.num && g.stamp === layoutStamp && panel.menu === "Arrange"
        if (valid && !mode) selectedId = windowAt(point)?.id === id ? id ?? 0 : 0
        let command = "", send = null
        if (valid && mode === "move" && canMove(windows.find(win => win.id === id))) {
            // With a layer holding keyboard focus Sway can follow a moved
            // container. Arrange is a send-only gesture: stay on its source.
            if (drop >= 1 && drop <= panel.workspaceCount)
                send = { target: drop, id: id }
            else if (edge && allowEdges) command = "[con_id=" + id + "] move " + edge
            else if (canMove(windows.find(win => win.id === swapId)))
                command = "[con_id=" + id + "] swap container with con_id " + swapId
        } else if (valid && mode === "resize" && delta && usableId(d.id)
                && dividers.some(line => sameDivider(line, d))) {
            // The handle identifies the child before the line. Grow or shrink its trailing edge.
            command = "[con_id=" + d.id + "] resize " + (delta > 0 ? "grow " : "shrink ")
                + (d.axis === "x" ? "right " : "down ") + Math.abs(delta) + " px"
        }
        const directional = !!edge
        reset()
        if (command || send) {
            // Resizes made outside Arrange may emit no event. Validate again
            // against a snapshot requested after release, not just the cached tree.
            queued = { command, send, stamp: g.stamp, num: g.num, directional }
            verifyTimeout.restart()
            tree.refresh()
        }
    }
    function applyQueued() {
        // An in-flight snapshot can finish before the requested follow-up starts.
        if (tree.pending || !queued) return
        const edit = queued
        queued = null
        verifyTimeout.stop()
        if (panel.menu !== "Arrange" || !visible || edit.num !== active?.num
                || edit.stamp !== layoutStamp || (edit.directional && !allowEdges) || fullscreen || panel.isFullscreen) return
        if (edit.send) panel.run("workspace", ["send", String(edit.send.target), String(edit.send.id)], true)
        else panel.sway(edit.command)
        tree.refresh()
        followup.restart()
    }

    onWindowsChanged: if (!windows.some(win => win.id === selectedId)) selectedId = 0
    onLayoutStampChanged: {
        reset()
        queued = null
    }
    onFactorChanged: reset()
    onWidthChanged: reset()
    onHeightChanged: reset()
    onVisibleChanged: {
        if (visible) tree.refresh()
        else {
            reset()
            queued = null
        }
    }
    Component.onCompleted: tree.refresh()

    Connections {
        target: arrange.tree
        function onRawTreeChanged() {
            if (arrange.queued && !arrange.tree.pending) Qt.callLater(arrange.applyQueued)
        }
    }
    Timer {
        id: verifyTimeout
        interval: 1200
        onTriggered: arrange.queued = null
    }
    Timer {
        id: followup
        interval: 220
        onTriggered: arrange.tree.refresh()
    }

    Row {
        id: actions
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: panel.ui.gap }
        height: panel.ui.control
        spacing: panel.ui.gap
        readonly property real unit: (width - 2 * spacing) / 3
        Key {
            width: actions.unit; height: actions.height
            label: "Focus"
            enabled: arrange.selectedId > 0
            muted: !enabled
            onActivated: {
                if (!arrange.windows.some(w => w.id === arrange.selectedId)) return
                panel.sway("[con_id=" + arrange.selectedId + "] focus")
                panel.dismiss()
            }
        }
        Key {
            width: actions.unit
            height: actions.height
            label: "Focused window controls"
            wrap: true
            onActivated: panel.menu = "Windows"
        }
        Key { width: actions.unit; height: actions.height; label: "Done"; onActivated: panel.dismiss() }
    }

    Item {
        id: preview
        anchors { top: actions.bottom; bottom: targets.top; left: parent.left; right: parent.right; margins: panel.ui.gap }
        Rectangle {
            id: canvas
            anchors.centerIn: parent
            width: arrange.bounds.width * arrange.factor
            height: arrange.bounds.height * arrange.factor
            visible: width > 0 && height > 0
            color: panel.paletteData.bg
            border.color: panel.paletteData.inactive
            clip: true
            Repeater {
                model: arrange.windows
                delegate: Rectangle {
                    id: thumbnail
                    required property var modelData
                    readonly property rect box: arrange.area(modelData.rect)
                    readonly property bool selected: arrange.selectedId === modelData.id || arrange.swapId === modelData.id
                    readonly property bool pressed: arrange.gesture?.win?.id === modelData.id && arrange.mode !== "resize"
                    readonly property bool inverted: selected || pressed
                    x: box.x; y: box.y; width: box.width; height: box.height
                    z: arrange.stacking(modelData)
                    clip: true
                    color: inverted ? panel.paletteData.focused : panel.paletteData.bg
                    border.color: inverted ? panel.paletteData.bg : panel.paletteData.fg
                    border.width: modelData.floating || arrange.swapId === modelData.id ? 3 : 1
                    Accessible.role: Accessible.Button
                    Accessible.name: "Select " + arrange.title(modelData)
                    Accessible.onPressAction: arrange.selectedId = modelData.id
                    Row {
                        anchors { left: parent.left; right: parent.right; margins: 8; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Image {
                            id: appIcon
                            visible: parent.width >= 32 && thumbnail.height >= 28
                            width: visible ? 16 : 0; height: width
                            sourceSize.width: 24; sourceSize.height: 24
                            source: visible ? arrange.icon(thumbnail.modelData) : ""
                        }
                        Text {
                            visible: width >= 16 && thumbnail.height >= 22
                            width: parent.width - (appIcon.visible ? appIcon.width + parent.spacing : 0)
                            anchors.verticalCenter: parent.verticalCenter
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: arrange.title(thumbnail.modelData)
                            color: thumbnail.inverted ? panel.paletteData.bg : panel.paletteData.fg
                            font.family: panel.settings.mono
                            font.pixelSize: panel.ui.type.body - 1
                        }
                    }
                }
            }
            Repeater {
                model: arrange.dividers
                delegate: Rectangle {
                    required property var modelData
                    readonly property rect box: arrange.area(modelData)
                    readonly property bool vertical: modelData.axis === "x"
                    readonly property bool resizing: arrange.mode === "resize" && arrange.sameDivider(modelData, arrange.gesture?.divider)
                    readonly property int thickness: resizing ? 4 : 2
                    readonly property real offset: resizing ? arrange.delta * arrange.factor : 0
                    x: box.x + (vertical ? offset - thickness / 2 : 0)
                    y: box.y + (vertical ? 0 : offset - thickness / 2)
                    width: vertical ? thickness : box.width
                    height: vertical ? box.height : thickness
                    z: resizing ? 8 : 1
                    color: resizing ? panel.paletteData.focused : panel.paletteData.inactive
                }
            }
            Repeater {
                model: arrange.allowEdges && arrange.mode === "move" ? ["left", "up", "right", "down"] : []
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool vertical: index % 2 === 0
                    readonly property bool hot: arrange.edge === modelData
                    width: vertical ? 48 : canvas.width - 96
                    height: vertical ? canvas.height - 96 : 48
                    x: vertical ? (index === 0 ? 0 : canvas.width - width) : 48
                    y: vertical ? 48 : (index === 1 ? 0 : canvas.height - height)
                    z: 10
                    color: hot ? panel.paletteData.focused : panel.paletteData.bg
                    border.color: panel.paletteData.inactive
                    Text {
                        anchors.centerIn: parent
                        text: ["←", "↑", "→", "↓"][parent.index]
                        font.family: panel.settings.mono; font.pixelSize: panel.ui.type.glyph
                        color: parent.hot ? panel.paletteData.bg : panel.paletteData.fg
                    }
                }
            }
        }
        MouseArea {
            anchors.fill: canvas
            preventStealing: true
            onPressed: mouse => arrange.begin(Qt.point(mouse.x, mouse.y))
            onPositionChanged: mouse => { if (pressed) arrange.update(Qt.point(mouse.x, mouse.y)) }
            onReleased: mouse => arrange.finish(Qt.point(mouse.x, mouse.y))
            onCanceled: arrange.reset()
        }
    }

    Row {
        id: targets
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: panel.ui.gap }
        height: panel.ui.control
        spacing: 4
        Repeater {
            model: panel.workspaceCount
            delegate: Key {
                required property int index
                readonly property int num: index + 1
                width: (targets.width - targets.spacing * (panel.workspaceCount - 1)) / panel.workspaceCount
                height: targets.height
                label: String(num)
                accessibleLabel: "Workspace " + num
                selected: arrange.active?.num === num || arrange.drop === num
                border.width: arrange.drop === num ? 3 : 0
                border.color: panel.paletteData.fg
                onActivated: if (arrange.active?.num !== num) {
                    panel.run("workspace", ["switch", String(num)], true)
                }
            }
        }
    }
}
