import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

PanelWindow {
    id: alerts
    property bool dnd: false
    property var history: []
    readonly property var live: server.trackedNotifications.values
    function tag(n) { return n.hints["x-canonical-private-synchronous"] ?? "" }
    function level(n) { return ["volume", "brightness"].includes(tag(n)) ? tag(n) : "" }
    function quiet(n) { return dnd && n.urgency !== NotificationUrgency.Critical && !level(n) }
    function toggleDnd() {
        dnd = !dnd
        feedback.restart()
    }
    NotificationServer {
        id: server
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        persistenceSupported: false
        onNotification: n => {
            n.tracked = true
            const key = alerts.tag(n)
            if (!n.transient && !key) {
                const entry = { id: n.id, summary: n.summary, body: n.body, appName: n.appName, appIcon: n.appIcon }
                alerts.history = [entry].concat(alerts.history.filter(item => item.id !== n.id)).slice(0, 30)
            }
            if (!key && !alerts.dnd) panel.run("notificationLed", [], true)
            if (key) {
                for (const old of Array.from(alerts.live)) {
                    if (old.id !== n.id && old.appName === n.appName && alerts.tag(old) === key) old.expire()
                }
            }
        }
    }
    screen: panel.screen
    visible: feedback.running || live.length > 0
    implicitWidth: Math.min(panel.cornerWidth, panel.screen.width)
    implicitHeight: Math.max(1, Math.min(stack.implicitHeight, panel.screen.height * 0.65))
    anchors { top: true; right: true }
    margins.top: panel.topHeight
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    Timer { id: feedback; interval: 1200 }

    // Keep expiry independent of the three visible slots. New arrivals must
    // not restart older timers or strand a hidden notification indefinitely.
    Repeater {
        model: server.trackedNotifications
        delegate: Item {
            id: lifetime
            required property var modelData
            readonly property bool quiet: alerts.quiet(modelData)
            Timer {
                id: expiry
                interval: lifetime.quiet ? 1 : lifetime.modelData.expireTimeout > 0 ? lifetime.modelData.expireTimeout : 5000
                running: lifetime.quiet || lifetime.modelData.expireTimeout > 0 || (lifetime.modelData.expireTimeout < 0 && lifetime.modelData.urgency !== NotificationUrgency.Critical)
                onTriggered: lifetime.modelData.expire()
            }
            Connections {
                target: lifetime.modelData
                function onSummaryChanged() { if (expiry.running) expiry.restart() }
                function onBodyChanged() { if (expiry.running) expiry.restart() }
            }
        }
    }
    Flickable {
        anchors.fill: parent
        contentHeight: stack.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: stack
            width: alerts.width
            spacing: 4
            Rectangle {
                visible: feedback.running
                width: stack.width; height: panel.ui.control
                color: panel.paletteData.bg; border.color: panel.paletteData.inactive
                Text {
                    anchors.centerIn: parent
                    text: alerts.dnd ? "Do not disturb · On" : "Do not disturb · Off"
                    font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
                    color: panel.paletteData.fg
                }
            }
            Repeater {
                model: alerts.live.filter(n => !alerts.quiet(n)).slice(feedback.running ? -2 : -3).reverse()
                delegate: Rectangle {
                    id: card
                    required property var modelData
                    readonly property var n: modelData
                    readonly property bool critical: n.urgency === NotificationUrgency.Critical
                    readonly property int pad: panel.ui.gap + 2
                    readonly property var primary: n.actions.find(a => a.identifier === "default")
                    width: stack.width; height: content.implicitHeight
                    color: panel.paletteData.bg
                    border.width: critical ? 2 : 1
                    border.color: critical ? panel.paletteData.fg : panel.paletteData.inactive
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton | (card.primary ? Qt.LeftButton : Qt.NoButton)
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) card.n.dismiss()
                            else card.primary.invoke()
                        }
                    }
                    Column {
                        id: content
                        width: parent.width
                        Item {
                            width: parent.width
                            height: Math.max(panel.ui.control, message.implicitHeight + panel.ui.gap + 6)
                            NoticeText {
                                id: message
                                x: card.pad; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 2 * x - (closeKey.visible ? closeKey.width : 0)
                                notice: card.n; preview: true; level: alerts.level(card.n)
                            }
                            Key {
                                id: closeKey
                                visible: !panel.compact
                                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                width: panel.ui.control - 8; height: width
                                label: "×"; accessibleLabel: "Dismiss"
                                onActivated: card.n.dismiss()
                            }
                        }
                        Repeater {
                            model: card.n.actions.filter(a => !panel.compact || a.identifier !== "default")
                            delegate: Key {
                                required property var modelData
                                x: 2; width: content.width - 4
                                label: modelData.text || "Open"
                                onActivated: modelData.invoke()
                            }
                        }
                    }
                }
            }
        }
    }
}
