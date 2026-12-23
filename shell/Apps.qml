import QtQuick
import Quickshell

Item {
    id: drawer
    readonly property var apps: DesktopEntries.applications.values.slice().sort((a,b) => a.name.localeCompare(b.name))
    readonly property var byId: new Map(apps.map(app => [app.id, app]))
    // Filter only the view: closing a window or unpinning restores its slot.
    readonly property var dockIds: new Set(panel.dockIds)
    function inDrawer(id) { return byId.has(id) && !dockIds.has(id) }
    // A slot is a desktop ID or a named folder of IDs. Keep missing IDs so
    // temporarily unavailable exports don't destroy a user's arrangement.
    readonly property var slotsList: {
        const items = panel.arrangement ? JSON.parse(panel.arrangement) : panel.favorites.slice()
        const known = new Set()
        for (const item of items)
            for (const id of item.ids || [item]) known.add(id)
        return items.concat(apps.filter(app => !known.has(app.id)).map(app => app.id))
    }
    Timer {
        interval: 300
        running: drawer.apps.length > 0 && JSON.stringify(drawer.slotsList) !== panel.arrangement
        onTriggered: panel.saveArrangement(drawer.slotsList)
    }
    property int folder: -1
    property bool editing: false
    property bool typing: false
    property int selected: -1
    property int target: -1
    property string operation: ""
    readonly property var current: folder < 0 ? slotsList : slotsList[folder].ids
    readonly property string query: editing ? "" : field.text.trim().toLowerCase()
    readonly property var entries: {
        if (query) return apps.filter(app => inDrawer(app.id) && (app.name + " " + app.id + " " + (app.genericName || "")).toLowerCase().includes(query))
            .map(app => ({ item: app.id, pos: -1 }))
        return current.map((item,pos) => ({item, pos})).filter(e => (e.item.ids || [e.item]).some(id => inDrawer(id)))
    }
    function stopTyping() {
        typing = false
        field.focus = false
        Qt.inputMethod.hide()
    }
    function navigate(index, edit) {
        stopTyping()
        selected = -1
        folder = index
        editing = edit
        field.text = edit && index >= 0 ? slotsList[index].name : ""
        gridView.contentY = 0
    }
    function rename() {
        const items = slotsList.slice()
        items[folder] = { name: field.text.trim() || "Folder", ids: current }
        panel.saveArrangement(items)
        field.text = items[folder].name
        stopTyping()
    }
    function move(from, to, mode) {
        if (from < 0 || from === to) return
        const items = JSON.parse(JSON.stringify(slotsList))
        const list = folder < 0 ? items : items[folder].ids
        const source = list.splice(from, 1)[0]
        const at = to > from ? to - 1 : to
        if (mode === "out") {
            const original = folder
            items.splice(folder + 1, 0, source)
            if (!list.some(id => byId.has(id))) navigate(-1, true)
            if (!list.length) items.splice(original, 1)
        } else if (mode === "group") {
            if (list[at].ids) list[at].ids.push(source)
            else list[at] = { name: "Folder", ids: [list[at], source] }
        } else {
            list.splice(at + (mode === "after" ? 1 : 0), 0, source)
        }
        selected = -1
        panel.saveArrangement(items)
    }
    function activate(entry) {
        if (editing && selected >= 0) {
            if (selected === entry.pos) selected = -1
            else move(selected, entry.pos, selected < entry.pos ? "after" : "before")
        } else if (entry.item.ids) navigate(entry.pos, editing)
        else if (editing) selected = entry.pos
        else {
            const app = byId.get(entry.item)
            if (app.runInTerminal) panel.run("terminalRun", app.command)
            else panel.run("desktop", [app.id])
        }
    }
    Row {
        id: tools
        anchors.horizontalCenter: parent.horizontalCenter
        y: 28
        width: Math.min(parent.width - 32, 720)
        height: panel.barHeight
        Key {
            id: back
            visible: drawer.folder >= 0
            width: visible ? 56 : 0
            label: "‹"; size: 24
            accessibleLabel: "Back to applications"
            onActivated: {
                if (drawer.editing) drawer.rename()
                drawer.navigate(-1, drawer.editing)
            }
        }
        Rectangle {
            width: tools.width - back.width - done.width - action.width - pin.width - close.width
            radius: height / 2
            height: tools.height
            color: panel.paletteData.bg
            border.color: drawer.typing ? panel.paletteData.fg : panel.paletteData.inactive
            TextInput {
                id: field
                anchors.fill: parent
                anchors.leftMargin: 24; anchors.rightMargin: 24
                verticalAlignment: TextInput.AlignVCenter
                font.family: panel.settings.mono
                font.pixelSize: 16
                color: panel.paletteData.fg
                clip: true
                maximumLength: 80
                enabled: !drawer.editing || drawer.folder >= 0
                activeFocusOnPress: false
                onAccepted: {
                    if (drawer.editing) drawer.rename()
                    else if (drawer.query && drawer.entries.length) drawer.activate(drawer.entries[0])
                    else drawer.stopTyping()
                }
                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    color: panel.paletteData.fg
                    font: field.font
                    opacity: 0.7
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    visible: !field.displayText
                    text: drawer.editing ? (drawer.folder >= 0 ? "Folder name" : "Drag onto icon or edge")
                        : drawer.folder >= 0 ? drawer.slotsList[drawer.folder].name : "Search applications"
                }
                MouseArea {
                    anchors.fill: parent
                    visible: !drawer.typing
                    onClicked: {
                        drawer.typing = true
                        field.forceActiveFocus()
                        if (drawer.editing) field.selectAll()
                        Qt.inputMethod.show()
                    }
                }
            }
        }
        Key {
            id: action
            visible: drawer.editing ? drawer.folder >= 0 : !!field.text
            width: visible ? 88 : 0
            label: !drawer.editing ? "Clear" : drawer.selected >= 0 ? "Move out" : "Save"
            onActivated: {
                if (!drawer.editing) field.clear()
                else if (drawer.selected >= 0) drawer.move(drawer.selected, -1, "out")
                else drawer.rename()
            }
        }
        Key {
            id: pin
            readonly property var appId: drawer.current[drawer.selected]
            visible: drawer.editing && typeof appId === "string"
            width: visible ? 84 : 0
            label: "Pin"
            onActivated: {
                panel.toggleFavorite(appId)
                drawer.selected = -1
                if (drawer.folder >= 0 && !drawer.current.some(id => drawer.inDrawer(id))) drawer.navigate(-1, true)
            }
        }
        Key {
            id: done
            width: 80
            label: drawer.editing ? "Done" : "Edit"
            onActivated: {
                if (drawer.editing && drawer.folder >= 0) drawer.rename()
                drawer.navigate(drawer.query ? -1 : drawer.folder, !drawer.editing)
            }
        }
        Key {
            id: close
            label: "×"; size: 26; width: 56
            accessibleLabel: "Close applications"
            onActivated: panel.menu = ""
        }
    }
    Flickable {
        id: gridView
        anchors { top: tools.bottom; topMargin: 32; bottom: parent.bottom; bottomMargin: 12; horizontalCenter: parent.horizontalCenter }
        width: Math.min(parent.width - 48, 1120)
        contentHeight: grid.height
        contentWidth: width
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        onMovementStarted: drawer.stopTyping()
        Grid {
            id: grid
            columns: Math.max(2, Math.min(7, Math.floor(gridView.width / 150)))
            Repeater {
                model: drawer.entries
                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    readonly property var entry: modelData.item
                    readonly property int pos: modelData.pos
                    readonly property bool hot: pos >= 0 && drawer.target === pos
                    readonly property bool inverted: touch.pressed || (pos >= 0 && drawer.selected === pos)
                    width: gridView.width / grid.columns
                    height: 148
                    radius: 24
                    color: inverted ? panel.paletteData.focused : panel.paletteData.bg
                    border.width: hot && drawer.operation === "group" ? 3 : 0
                    border.color: panel.paletteData.fg
                    Accessible.role: Accessible.Button
                    Accessible.name: caption.text
                    Accessible.onPressAction: drawer.activate(modelData)
                    Rectangle {
                        visible: tile.hot && drawer.operation !== "group"
                        width: 4; height: parent.height
                        x: drawer.operation === "after" ? parent.width - width : 0
                        color: panel.paletteData.fg
                    }
                    Rectangle {
                        visible: !!tile.entry.ids
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 4; width: 88; height: 88; radius: 22
                        color: panel.paletteData.inactive; opacity: 0.32
                    }
                    Grid {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 12
                        columns: 2; spacing: 4
                        Repeater {
                            model: tile.entry.ids ? tile.entry.ids.filter(id => drawer.inDrawer(id)).slice(0,4) : [tile.entry]
                            delegate: Image {
                                required property string modelData
                                readonly property string iconName: drawer.byId.get(modelData)?.icon || modelData
                                width: tile.entry.ids ? 34 : 72
                                height: width
                                sourceSize: Qt.size(width, height)
                                source: iconName.startsWith("/") ? "file://" + iconName : Quickshell.iconPath(iconName, modelData)
                                Text {
                                    anchors.centerIn: parent
                                    visible: parent.status === Image.Error
                                    text: (drawer.byId.get(parent.modelData)?.name || "?").charAt(0)
                                    color: caption.color
                                    font.family: panel.settings.mono
                                    font.pixelSize: parent.width * 0.7
                                }
                            }
                        }
                    }
                    Text {
                        id: caption
                        x: 6; y: 98
                        width: parent.width - 12
                        horizontalAlignment: Text.AlignHCenter
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font.family: panel.settings.mono
                        font.pixelSize: 15
                        color: tile.inverted ? panel.paletteData.bg : panel.paletteData.fg
                        text: tile.entry.name || drawer.byId.get(tile.entry)?.name || ""
                    }
                    MouseArea {
                        id: touch
                        anchors.fill: parent
                        property bool dragging: false
                        preventStealing: dragging
                        onPressAndHold: {
                            if (tile.pos < 0) return
                            drawer.stopTyping()
                            drawer.editing = true
                            if (drawer.folder >= 0 && !field.text) field.text = drawer.slotsList[drawer.folder].name
                            drawer.selected = tile.pos
                            dragging = true
                        }
                        onPositionChanged: mouse => {
                            if (!dragging) return
                            const point = mapToItem(grid, mouse.x, mouse.y)
                            const hit = grid.childAt(point.x, point.y)
                            drawer.target = hit && hit !== tile ? hit.pos : -1
                            if (drawer.target < 0) return
                            const fraction = (point.x - hit.x) / hit.width
                            drawer.operation = drawer.folder < 0 && !tile.entry.ids && fraction > 0.25 && fraction < 0.75
                                ? "group" : fraction < 0.5 ? "before" : "after"
                        }
                        onCanceled: { dragging = false; drawer.target = -1 }
                        onReleased: {
                            const dest = drawer.target
                            drawer.target = -1
                            if (dragging && dest >= 0) drawer.move(tile.pos, dest, drawer.operation)
                            dragging = false
                        }
                        onClicked: drawer.activate(tile.modelData)
                    }
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 32
            visible: !drawer.entries.length
            text: "No applications found"
            color: panel.paletteData.fg
            font.family: panel.settings.mono
            font.pixelSize: 16
        }
    }
}
