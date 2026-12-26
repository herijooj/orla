import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

Rectangle {
    id: tray
    color: panel.paletteData.bg
    width: panel.width
    property bool keyboardDisabled: false
    Process {
        id: keyboardMode
        command: panel.settings.commands.keyboardMode ?? []
        running: panel.virtualInput
        stdout: StdioCollector { onStreamFinished: tray.keyboardDisabled = text.trim() === "disabled" }
    }
    component Action: Key {
        width: panel.ui.tile; height: tray.height
        size: panel.ui.type.symbol
    }
    property int dropIndex: -1
    property var sessionOrder: []
    function moveItem(from, to) {
        if (to < 0 || from === to || !groups[from] || !groups[to]) return
        // Running-only apps may move without becoming permanent favorites.
        const keys = groups.map(group => group.key)
        const source = keys[from]
        const pinned = keys.filter(key => panel.favorites.includes(key))
        keys.splice(to, 0, keys.splice(from, 1)[0])
        sessionOrder = keys
        if (!pinned.includes(source)) return
        const after = keys.filter(key => pinned.includes(key)).indexOf(source)
        if (pinned[after] !== source) panel.reorderFavorite(source, pinned[after])
    }
    readonly property var groups: {
        const apps = DesktopEntries.applications.values
        const items = new Map()
        for (const id of panel.favorites) {
            const app = apps.find(entry => entry.id === id)
            if (app) items.set(id, {app, windows: []})
        }
        for (const win of ToplevelManager.toplevels.values) {
            const app = DesktopEntries.heuristicLookup(win.appId)
            const id = app?.id || win.appId || win.title
            if (!items.has(id)) items.set(id, {app, windows: []})
            items.get(id).windows.push(win)
        }
        const result = []
        for (const key of sessionOrder) {
            if (items.has(key)) result.push(Object.assign({key}, items.get(key)))
            items.delete(key)
        }
        for (const [key, group] of items) result.push(Object.assign({key}, group))
        return result
    }
    Action {
        id: drawerButton
        label: "󰀻"; size: panel.compact ? 22 : 28; accessibleLabel: "Applications"
        selected: panel.menu === "Apps"
        onActivated: panel.toggle("Apps")
    }
    Action {
        id: searchButton
        anchors.left: drawerButton.right
        label: "󰍉"; accessibleLabel: "Search"
        selected: panel.menu === "Search"
        onActivated: panel.toggle("Search")
    }
    Action {
        visible: panel.virtualInput
        anchors.right: padButton.left
        label: tray.keyboardDisabled ? "󰌐" : "󰌌"; size: panel.ui.type.glyph
        selected: panel.oskVisible
        accessibleLabel: (panel.oskVisible ? "Hide" : "Show") + " keyboard; hold to "
            + (tray.keyboardDisabled ? "enable" : "disable") + " automatic opening"
        onActivated: panel.run("toggleKeyboard", [], true)
        onHeld: if (!keyboardMode.running) keyboardMode.exec(panel.settings.commands.keyboardMode.concat(["toggle"]))
    }
    Action {
        id: padButton
        visible: panel.virtualInput
        anchors.right: expandButton.left
        label: "󰟸"
        selected: panel.menu === "Touchpad" || panel.menu === "Keys"
        accessibleLabel: "Touchpad; hold for editing keys"
        onActivated: panel.toggle("Touchpad")
        onHeld: panel.toggle("Keys")
    }
    Action {
        id: expandButton
        anchors.right: closeButton.left
        label: panel.isFullscreen ? "󰊔" : "󰊓"
        size: panel.ui.type.glyph
        selected: panel.isFullscreen
        muted: !panel.hasWindow
        accessibleLabel: panel.isFullscreen ? "Restore layout" : "Expand focused window"
        onActivated: if (panel.hasWindow) panel.toggleExpand()
    }
    Action {
        id: closeButton
        anchors.right: parent.right
        label: hint.running ? "Hold ×" : "×"
        size: hint.running ? (panel.compact ? 11 : 14) : (panel.compact ? 22 : 28)
        clickOnly: panel.compact
        holdOnly: !panel.compact
        accessibleLabel: panel.compact ? "Close the focused window" : "Hold to close the focused window"
        onActivated: panel.compact ? panel.run("close") : hint.restart()
        onHeld: if (!panel.compact) panel.run("close")
        Timer { id: hint; interval: 1600 }
    }
    ListView {
        id: tasks
        readonly property int start: searchButton.x + searchButton.width + panel.ui.tilePad
        readonly property int endX: expandButton.x - (panel.virtualInput ? 2 : 0) * panel.ui.tile - panel.ui.tilePad
        width: Math.max(0, Math.min(count * panel.ui.tile, endX - start))
        x: Math.max(start, Math.min((tray.width - width) / 2, endX - width))
        anchors.verticalCenter: parent.verticalCenter
        height: panel.ui.tileHeight
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: tray.groups
        delegate: Rectangle {
            id: task
            required property var modelData
            required property int index
            readonly property var app: modelData.app
            readonly property var windows: modelData.windows
            readonly property int active: windows.indexOf(ToplevelManager.activeToplevel)
            width: panel.ui.tile; height: panel.ui.tileHeight; radius: panel.ui.tileRadius
            color: touch.pressed ? panel.paletteData.focused : "transparent"
            border.width: tray.dropIndex === index ? 2 : 0
            border.color: panel.paletteData.fg
            Accessible.role: Accessible.Button
            Accessible.name: app?.name || windows[0]?.title || "Window"
            Accessible.onPressAction: open()
            function launchAnother() {
                // Prefer the application's own new-window action. Some
                // single-instance apps only support their normal launcher.
                const action = app.actions.find(a => a.id === "new-window")
                    ?? app.actions.find(a => a.id === "New" && app.id === "Alacritty")
                if (action?.command.length) panel.run("desktopAction", action.command)
                else if (app.runInTerminal) panel.run("terminalRun", app.command)
                else panel.run("desktop", [app.id])
            }
            function open() {
                panel.dismiss()
                if (windows.length === 1 && active === 0) {
                    // Tapping the icon of the one focused window asks for
                    // another instance, not a no-op self-activation.
                    launchAnother()
                } else if (windows.length) {
                    const next = windows[(active + 1) % windows.length]
                    if (next !== ToplevelManager.activeToplevel) panel.restoreLayout()
                    next.activate()
                } else if (app.runInTerminal) panel.run("terminalRun", app.command)
                else panel.run("desktop", [app.id])
            }
            Image {
                anchors.centerIn: parent
                visible: !touch.sorting || (touch.moved && !touch.pinGesture)
                width: panel.ui.tileIcon; height: panel.ui.tileIcon
                fillMode: Image.PreserveAspectFit
                sourceSize: Qt.size(panel.ui.tileIcon, panel.ui.tileIcon)
                readonly property string icon: task.app?.icon || task.windows[0]?.appId || "application-x-executable"
                source: icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable")
            }
            Text {
                anchors.centerIn: parent
                visible: touch.sorting && (!touch.moved || touch.pinGesture)
                text: touch.pinGesture ? (panel.favorites.includes(task.app?.id) ? "Unpin" : "Pin")
                    : task.windows.length ? "New\nwindow" : "Open"
                horizontalAlignment: Text.AlignHCenter
                font.family: panel.settings.mono
                font.pixelSize: panel.ui.type.secondary
                color: panel.paletteData.bg
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 5; spacing: panel.compact ? 2 : 3
                Repeater {
                    model: Math.min(4, task.windows.length)
                    Rectangle {
                        required property int index
                        height: panel.compact ? 3 : 4; radius: height / 2
                        width: task.active === index ? (panel.compact ? 12 : 16) : (panel.compact ? 4 : 5)
                        color: panel.paletteData.fg
                    }
                }
            }
            MouseArea {
                id: touch
                anchors.fill: parent
                property bool sorting: false
                property bool held: false
                property bool moved: false
                property bool pinGesture: false
                property point origin
                // A real pointer drags immediately. A synthesized touch must
                // still be able to scroll an overflowing dock before the hold.
                property bool directDrag: false
                preventStealing: directDrag || sorting
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                pressAndHoldInterval: 650
                // Own hold timer instead of MouseArea.pressAndHold: synthesized
                // touch presses get stolen/cancelled by ancestor gesture
                // areas before pressAndHold can fire.
                Timer {
                    id: holdTimer
                    interval: 600
                    onTriggered: { touch.sorting = true; touch.held = true }
                }
                onPressed: mouse => {
                    directDrag = mouse.source === Qt.MouseEventNotSynthesized
                    origin = Qt.point(mouse.x, mouse.y)
                    moved = false
                    pinGesture = false
                    sorting = false
                    held = false
                    if (mouse.button === Qt.LeftButton && task.app?.id) holdTimer.start()
                }
                onPressAndHold: mouse => {
                    if (mouse.button === Qt.LeftButton && task.app?.id && !moved) { sorting = true; held = true }
                }
                onPositionChanged: mouse => {
                    if (!(mouse.buttons & Qt.LeftButton) || (!sorting && !directDrag)) return
                    const dx = mouse.x - origin.x, dy = mouse.y - origin.y
                    // Once the hold has engaged, ordinary finger drift must
                    // not convert "New window" into a drag: require a
                    // deliberate swipe of most of a tile.
                    if (Math.hypot(dx, dy) > (directDrag ? 7 : (held ? panel.ui.tile * 0.75 : 12))) {
                        moved = true
                        sorting = true
                        holdTimer.stop()
                    }
                    if (!moved) return
                    pinGesture = !!task.app?.id && dy < -(panel.ui.tileHeight - 16) && Math.abs(dx) < 40
                    tray.dropIndex = -1
                    if (pinGesture) return
                    const point = mapToItem(tasks.contentItem, mouse.x, mouse.y)
                    tray.dropIndex = tasks.indexAt(point.x, point.y)
                }
                onCanceled: { holdTimer.stop(); sorting = false; tray.dropIndex = -1 }
                onReleased: {
                    holdTimer.stop()
                    if (!sorting) return
                    const target = tray.dropIndex
                    tray.dropIndex = -1
                    sorting = false
                    if (pinGesture) panel.toggleFavorite(task.app.id)
                    else if (!moved) task.launchAnother()
                    else tray.moveItem(task.index, target)
                }
                onClicked: mouse => {
                    // A hold already consumed this press (release launched a
                    // new window / toggled pin / reordered): do not also
                    // focus-cycle the running windows.
                    if (held) { held = false; return }
                    if (moved) return
                    if (mouse.button === Qt.RightButton) {
                        if (task.app?.id) panel.toggleFavorite(task.app.id)
                    } else task.open()
                }
            }
        }
    }
}
