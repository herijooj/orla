pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

Item {
    id: overview

    readonly property var live: panel.workspaceTree?.workspaces ?? []
    readonly property var workspaces: frozen ?? live
    // Keep the active workspace visible without reflowing the grid mid-drag.
    readonly property var visibleWorkspaces: panel.hideEmptyWorkspaces
        ? workspaces.filter(ws => ws.windows.length > 0 || ws.active)
        : workspaces
    readonly property var emptyDestinations: panel.hideEmptyWorkspaces
        ? [...workspaces.filter(ws => ws.windows.length === 0 && !ws.active),
           ...(panel.settings.dynamicWorkspaces ? [{ num: workspaces.length + 1, plus: true }] : [])]
        : []
    readonly property int visibleCount: visibleWorkspaces.length
    readonly property bool showEmptyDestinations: dragging && panel.hideEmptyWorkspaces && emptyDestinations.length > 0
    readonly property real emptyCellWidth: emptyDestinations.length > 0
        ? Math.max(0, (width - 2 * pad - (emptyDestinations.length - 1) * gap) / emptyDestinations.length)
        : 0
    readonly property real emptyCellHeight: panel.ui.control
    property var frozen: null
    property int selection: 0
    readonly property int selected: selection || workspaces.find(ws => ws.active)?.num || 1
    readonly property var listed: workspaces[selected - 1]?.windows ?? []
    property double closeId: 0
    property double pressedId: 0
    property string dragTitle: ""
    property point start: Qt.point(0, 0)
    property point pointer: start
    property bool dragging: false
    property bool moved: false
    property int drop: 0

    readonly property int columns: width > height ? Math.ceil(Math.sqrt((visibleCount + 1) * 1.4)) : 2
    readonly property int rows: Math.ceil((visibleCount + 1) / columns)
    readonly property int pad: panel.ui.gap
    readonly property int gap: panel.ui.gap
    readonly property real cellWidth: Math.max(0, (width - 2 * pad - (columns - 1) * gap) / columns)
    readonly property real cellHeight: Math.max(0, (height - 2 * pad - (rows - 1) * gap) / rows)

    function cellX(index) { return pad + (index % columns) * (cellWidth + gap) }
    function cellY(index) { return pad + Math.floor(index / columns) * (cellHeight + gap) }
    function emptyCellX(index) { return pad + index * (emptyCellWidth + gap) }
    function emptyCellY() { return height - emptyCellHeight - pad }
    function workspaceAt(point) {
        if (showEmptyDestinations) for (let index = 0; index < emptyDestinations.length; ++index) {
            const x = emptyCellX(index), y = emptyCellY()
            if (point.x >= x && point.x < x + emptyCellWidth && point.y >= y && point.y < y + emptyCellHeight)
                return emptyDestinations[index].num
        }
        for (let index = 0; index < visibleWorkspaces.length; ++index) {
            const x = cellX(index), y = cellY(index)
            if (point.x >= x && point.x < x + cellWidth && point.y >= y && point.y < y + cellHeight)
                return visibleWorkspaces[index].num
        }
        return 0
    }
    function title(win) { return win.title || win.appId || "Untitled" }
    function icon(win) {
        const name = DesktopEntries.heuristicLookup(win.appId || "")?.icon || win.appId || "application-x-executable"
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, "application-x-executable")
    }
    function stacking(win) {
        return (win.fullscreen ? 4 : win.floating ? 2 : 0) + (win.focused ? 1 : 0)
    }
    function showList(num) {
        selection = num
        closeId = 0
    }
    function switchTo(num) {
        panel.run("workspace", ["switch", String(num)], true)
        panel.dismiss()
    }
    function hasWindow(num, id) {
        return id > 0 && !!live[num - 1]?.windows.some(win => win.id === id)
    }
    function focusWindow(num, id) {
        if (!hasWindow(num, id)) return
        panel.sway("[con_id=" + id + "] focus")
        panel.dismiss()
    }
    function closeWindow(num, id) {
        if (!panel.compact && closeId !== id) {
            closeId = id
            return
        }
        closeId = 0
        if (hasWindow(num, id)) panel.sway("[con_id=" + id + "] kill")
    }
    function begin(point, win) {
        // Keep the rendered rectangles and hit targets on the same snapshot
        // until release. Always check the original ID against the live tree.
        frozen = workspaces
        start = point
        pointer = point
        pressedId = win?.id ?? 0
        dragTitle = win ? title(win) : ""
        moved = false
    }
    function update(point, num) {
        if (frozen === null) return
        pointer = point
        const dx = point.x - start.x, dy = point.y - start.y
        if (dx * dx + dy * dy >= 12 * 12) moved = true
        dragging = moved && pressedId > 0
        const target = dragging ? workspaceAt(point) : 0
        drop = target !== num ? target : 0
    }
    function reset() {
        dragging = false
        moved = false
        pressedId = 0
        drop = 0
        frozen = null
    }
    function finish(point, num) {
        if (frozen === null) return
        update(point, num)
        const id = pressedId, target = drop
        const tap = !moved && workspaceAt(point) === num
        reset()
        if (target && hasWindow(num, id)) {
            panel.run("workspace", ["send", String(target), String(id)], true)
            showList(target)
        } else if (tap) {
            if (id) focusWindow(num, id)
            else switchTo(num)
        }
    }

    onSelectedChanged: {
        closeId = 0
        list?.positionViewAtBeginning()
    }
    onCellWidthChanged: reset()
    onCellHeightChanged: reset()

    Repeater {
        model: visibleWorkspaces
        delegate: Rectangle {
            id: card
            required property int index
            required property var modelData
            readonly property int num: modelData.num
            readonly property var workspace: modelData
            readonly property var windows: workspace?.windows ?? []
            readonly property bool highlighted: overview.drop === num
            x: overview.cellX(index)
            y: overview.cellY(index)
            width: overview.cellWidth
            height: overview.cellHeight
            color: panel.paletteData.bg
            border.width: highlighted ? 3 : 0
            border.color: panel.paletteData.fg
            clip: true

            Item {
                id: preview
                anchors { top: header.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; margins: 8; topMargin: 4 }
                // Sway removes inactive empty workspaces. Keep their drop areas
                // the same shape as the current output, without placeholder text.
                readonly property var bounds: card.workspace?.rect?.width > 0 ? card.workspace.rect
                    : Qt.rect(0, 0, panel.screen.width, panel.screen.height)
                readonly property real scaleFactor: bounds?.width > 0 && bounds?.height > 0
                    ? Math.max(0, Math.min(width / bounds.width, height / bounds.height)) : 0
                function area(win) {
                    const rect = win.rect
                    if (!rect || scaleFactor <= 0) return Qt.rect(0, 0, 0, 0)
                    const s = scaleFactor
                    return Qt.rect((rect.x - bounds.x) * s, (rect.y - bounds.y) * s,
                        Math.max(0, rect.width * s), Math.max(0, rect.height * s))
                }
                function windowAt(point) {
                    if (!canvas.contains(point)) return null
                    let hit = null
                    for (const win of card.windows) {
                        const box = area(win)
                        if (point.x >= box.x && point.y >= box.y && point.x < box.x + box.width && point.y < box.y + box.height
                            && (!hit || overview.stacking(win) >= overview.stacking(hit))) hit = win
                    }
                    return hit
                }
                Rectangle {
                    id: canvas
                    anchors.centerIn: parent
                    width: (preview.bounds?.width ?? 0) * preview.scaleFactor
                    height: (preview.bounds?.height ?? 0) * preview.scaleFactor
                    visible: width > 0 && height > 0
                    clip: true
                    color: panel.paletteData.bg
                    border.color: panel.paletteData.inactive
                    Repeater {
                        model: card.windows
                        delegate: Rectangle {
                            id: thumbnail
                            required property var modelData
                            readonly property rect area: preview.area(modelData)
                            readonly property bool pressed: overview.pressedId === modelData.id && !overview.moved
                            readonly property bool inverted: !!modelData.focused !== pressed
                            readonly property color ink: inverted ? panel.paletteData.bg : panel.paletteData.fg
                            x: area.x; y: area.y; width: area.width; height: area.height
                            z: overview.stacking(modelData)
                            clip: true
                            color: inverted ? panel.paletteData.focused : panel.paletteData.bg
                            border.color: inverted ? panel.paletteData.bg : panel.paletteData.fg
                            border.width: modelData.floating && width >= 8 && height >= 8 ? 2 : 1
                            Row {
                                readonly property bool compact: thumbnail.width < 96
                                anchors.centerIn: parent
                                width: compact ? 16 : thumbnail.width - 8
                                spacing: 4
                                Image {
                                    id: appIcon
                                    visible: thumbnail.width >= 24 && thumbnail.height >= 24
                                    width: visible ? 16 : 0; height: width
                                    sourceSize.width: 24; sourceSize.height: 24
                                    source: visible ? overview.icon(thumbnail.modelData) : ""
                                }
                                Text {
                                    visible: !parent.compact && thumbnail.height >= 22
                                    width: parent.width - (appIcon.visible ? appIcon.width + parent.spacing : 0)
                                    anchors.verticalCenter: parent.verticalCenter
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    text: overview.title(thumbnail.modelData)
                                    color: thumbnail.ink
                                    font.family: panel.settings.mono
                                    font.pixelSize: panel.ui.type.body - 1
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: header
                x: 4; y: 4
                width: Math.max(0, parent.width - 8)
                height: Math.min(panel.compact ? 36 : 48, Math.max(0, parent.height - 8))
                readonly property bool pressed: overview.frozen !== null && gesture.pressed && !overview.pressedId && !overview.moved
                readonly property bool inverted: (!!card.workspace?.active !== pressed) || card.highlighted
                color: inverted ? panel.paletteData.focused : panel.paletteData.bg
                Text {
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    text: card.num
                    color: header.inverted ? panel.paletteData.bg : panel.paletteData.fg
                    font.family: panel.settings.mono
                    font.pixelSize: panel.ui.type.title
                }
                Accessible.role: Accessible.Button
                Accessible.name: "Switch to workspace " + card.num
                Accessible.onPressAction: overview.switchTo(card.num)
            }
            MouseArea {
                id: gesture
                anchors.fill: parent
                preventStealing: true
                onPressed: mouse => overview.begin(mapToItem(overview, mouse.x, mouse.y),
                    preview.windowAt(mapToItem(canvas, mouse.x, mouse.y)))
                onPositionChanged: mouse => {
                    if (pressed) overview.update(mapToItem(overview, mouse.x, mouse.y), card.num)
                }
                onReleased: mouse => overview.finish(mapToItem(overview, mouse.x, mouse.y), card.num)
                onCanceled: overview.reset()
            }
            Rectangle {
                visible: card.windows.length > 0
                anchors { right: header.right; top: header.top }
                width: Math.min(panel.compact ? 56 : 64, Math.max(0, header.width - 28)); height: header.height
                color: panel.paletteData.bg
                Key {
                    anchors.fill: parent
                    label: "List"; size: panel.ui.type.body - 1
                    selected: overview.selected === card.num
                    accessibleLabel: "List windows on workspace " + card.num
                    onActivated: overview.showList(card.num)
                }
            }
        }
    }

    Item {
        x: overview.cellX(overview.visibleCount); y: overview.cellY(overview.visibleCount)
        width: overview.cellWidth; height: overview.cellHeight
        clip: true
        Text {
            id: listHeading
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: panel.ui.gap }
            height: panel.compact ? 20 : 24
            text: "Workspace " + overview.selected
            elide: Text.ElideRight
            color: panel.paletteData.fg
            font.family: panel.settings.mono
            font.pixelSize: panel.ui.type.title
            Accessible.role: Accessible.Heading
            Accessible.name: text
        }
        ListView {
            id: list
            anchors { top: listHeading.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; margins: 4 }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: overview.listed
            delegate: Item {
                id: row
                required property var modelData
                readonly property int workspaceNum: overview.selected
                readonly property bool confirming: overview.closeId === modelData.id
                width: ListView.view.width
                height: panel.ui.listRow
                Key {
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: close.left }
                    leftAligned: true
                    label: (row.confirming ? "Cancel: " : "") + overview.title(row.modelData)
                    accessibleLabel: row.confirming ? "Cancel closing " + overview.title(row.modelData)
                        : "Focus " + overview.title(row.modelData)
                    selected: !row.confirming && !!row.modelData.focused
                    onActivated: {
                        if (row.confirming) overview.closeId = 0
                        else overview.focusWindow(row.workspaceNum, row.modelData.id)
                    }
                }
                Key {
                    id: close
                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                    width: Math.min(panel.compact ? 64 : 80, Math.max(panel.compact ? 44 : 48, parent.width * 0.44))
                    size: panel.ui.type.body - 1
                    clickOnly: panel.compact
                    label: row.confirming ? "Confirm" : "Close"
                    selected: row.confirming
                    accessibleLabel: (row.confirming ? "Confirm closing " : "Close ") + overview.title(row.modelData)
                    onActivated: overview.closeWindow(row.workspaceNum, row.modelData.id)
                }
            }
            Text {
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                visible: list.count === 0
                text: "No windows"
                elide: Text.ElideRight
                color: panel.paletteData.fg
                font.family: panel.settings.mono
                font.pixelSize: panel.ui.type.body
            }
        }
    }

    Item {
        id: emptyDestinationsRow
        visible: overview.showEmptyDestinations
        x: overview.pad
        y: overview.emptyCellY()
        width: overview.width - 2 * overview.pad
        height: overview.emptyCellHeight
        z: 1
        Row {
            anchors.fill: parent
            spacing: overview.gap
            Repeater {
                model: overview.emptyDestinations
                delegate: Rectangle {
                    required property int index
                    required property var modelData
                    width: overview.emptyCellWidth
                    height: emptyDestinationsRow.height
                    color: panel.paletteData.bg
                    border.width: overview.drop === modelData.num ? 3 : 1
                    border.color: panel.paletteData.fg
                    Text {
                        anchors.fill: parent
                        text: modelData.plus ? "+" : modelData.num
                        color: panel.paletteData.fg
                        font.family: panel.settings.mono
                        font.pixelSize: panel.ui.type.title
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }

    Rectangle {
        visible: overview.dragging
        z: 2
        width: Math.min(200, overview.width)
        height: panel.compact ? 28 : 32
        x: Math.max(0, Math.min(overview.width - width, overview.pointer.x - width / 2))
        y: Math.max(0, Math.min(overview.height - height, overview.pointer.y - height - 12))
        color: panel.paletteData.focused
        Text {
            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
            verticalAlignment: Text.AlignVCenter
            text: overview.dragTitle
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: panel.paletteData.bg
            font.family: panel.settings.mono
            font.pixelSize: panel.ui.type.body - 1
        }
    }
}
