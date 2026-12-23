import QtQuick
import Quickshell
import Quickshell.Wayland

Rectangle {
    id: tray
    color: panel.paletteData.bg
    border.color: panel.paletteData.inactive
    radius: 22
    width: Math.min(panel.width - 24, 144 + groups.length * 64)
    property int dropIndex: -1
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
        return Array.from(items.values())
    }
    Key {
        x: 8; anchors.verticalCenter: parent.verticalCenter
        width: 64; height: 60; radius: 16
        label: "󰀻"; size: 28; accessibleLabel: "Applications"
        selected: panel.menu === "Apps"
        onActivated: panel.toggle("Apps")
    }
    Key {
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        width: 64; height: 60; radius: 16
        label: hint.running ? "Hold ×" : "×"
        size: hint.running ? 14 : 28
        accessibleLabel: "Hold to close the focused window"
        onActivated: hint.restart()
        onHeld: panel.run("close")
        Timer { id: hint; interval: 1600 }
    }
    ListView {
        id: tasks
        anchors { left: parent.left; right: parent.right; leftMargin: 72; rightMargin: 72; verticalCenter: parent.verticalCenter }
        height: 60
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
            width: 64; height: 60; radius: 16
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
                if (windows.length) {
                    const next = windows[(active + 1) % windows.length]
                    if (next !== ToplevelManager.activeToplevel) panel.restoreLayout()
                    next.activate()
                } else if (app.runInTerminal) panel.run("terminalRun", app.command)
                else panel.run("desktop", [app.id])
            }
            Image {
                anchors.centerIn: parent
                visible: !touch.sorting || (touch.moved && !touch.pinGesture)
                width: 46; height: 46
                fillMode: Image.PreserveAspectFit
                sourceSize: Qt.size(46, 46)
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
                font.pixelSize: 13
                color: panel.paletteData.bg
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 55; spacing: 3
                Repeater {
                    model: Math.min(4, task.windows.length)
                    Rectangle {
                        required property int index
                        height: 4; radius: 2
                        width: task.active === index ? 16 : 5
                        color: panel.paletteData.fg
                    }
                }
            }
            MouseArea {
                id: touch
                anchors.fill: parent
                property bool sorting: false
                property bool moved: false
                property bool pinGesture: false
                property point origin
                preventStealing: sorting
                pressAndHoldInterval: 650
                onPressedChanged: panel.holdChrome(pressed)
                onPressAndHold: mouse => {
                    if (!task.app?.id) return
                    origin = Qt.point(mouse.x, mouse.y)
                    moved = false
                    pinGesture = false
                    sorting = true
                }
                onPositionChanged: mouse => {
                    if (!sorting) return
                    const dx = mouse.x - origin.x, dy = mouse.y - origin.y
                    if (Math.hypot(dx, dy) > 12) moved = true
                    if (!moved) return
                    pinGesture = dy < -44 && Math.abs(dx) < 40
                    tray.dropIndex = -1
                    if (pinGesture || !panel.favorites.includes(task.app.id)) return
                    const point = mapToItem(tasks.contentItem, mouse.x, mouse.y)
                    const dest = tasks.indexAt(point.x, point.y)
                    tray.dropIndex = panel.favorites.includes(tray.groups[dest]?.app?.id) ? dest : -1
                }
                onCanceled: { sorting = false; tray.dropIndex = -1 }
                onReleased: {
                    if (!sorting) return
                    const target = tray.groups[tray.dropIndex]?.app?.id
                    tray.dropIndex = -1
                    sorting = false
                    if (pinGesture) panel.toggleFavorite(task.app.id)
                    else if (!moved) task.launchAnother()
                    else if (target) panel.reorderFavorite(task.app.id, target)
                }
                onClicked: task.open()
            }
        }
    }
}
