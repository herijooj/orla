import QtQuick

Item {
    id: power
    implicitHeight: 3 * panel.ui.control
    Component.onCompleted: forceActiveFocus()
    property string pending: ""
    property int keyboardIndex: 0
    property int pendingIndex: -1
    readonly property var choices: [
        ["󰌾  Lock", "lock"], ["󰤄  Suspend", "suspend"], ["󰒲  Hibernate", "hibernate"],
        ["󰍃  Log out", "logout"], ["󰜉  Restart", "restart"], ["⏻  Power off", "shutdown"]
    ]
    function activateChoice(index) {
        if (index < 0 || index >= choices.length || !panel.has(choices[index][1])) return
        if (index < 3) panel.run(choices[index][1])
        else {
            pendingIndex = index
            pending = choices[index][1]
        }
    }
    function activateConfirmation(confirm) {
        if (!pending) return
        if (confirm) {
            if (!guard.running) panel.run(pending)
        } else pending = ""
    }
    function handleEscape() {
        if (pending) pending = ""
        else panel.dismiss()
    }
    function moveMain(dx, dy) {
        const row = Math.floor(keyboardIndex / 2)
        const column = keyboardIndex % 2
        keyboardIndex = ((row + dy + 3) % 3) * 2 + (column + dx + 2) % 2
    }
    function moveConfirmation(delta) {
        keyboardIndex = (keyboardIndex + delta + 2) % 2
    }
    function activateCurrent() {
        if (pending) activateConfirmation(keyboardIndex === 1)
        else activateChoice(keyboardIndex)
    }
    Keys.onLeftPressed: event => {
        event.accepted = true
        if (pending) moveConfirmation(-1)
        else moveMain(-1, 0)
    }
    Keys.onRightPressed: event => {
        event.accepted = true
        if (pending) moveConfirmation(1)
        else moveMain(1, 0)
    }
    Keys.onUpPressed: event => {
        event.accepted = true
        if (pending) moveConfirmation(-1)
        else moveMain(0, -1)
    }
    Keys.onDownPressed: event => {
        event.accepted = true
        if (pending) moveConfirmation(1)
        else moveMain(0, 1)
    }
    Keys.onReturnPressed: event => { event.accepted = true; activateCurrent() }
    Keys.onEnterPressed: event => { event.accepted = true; activateCurrent() }
    Keys.onSpacePressed: event => { event.accepted = true; activateCurrent() }
    Keys.onEscapePressed: event => { event.accepted = true; handleEscape() }
    Column {
        anchors.centerIn: parent
        width: power.width
        visible: !power.pending
        Grid {
            columns: 2
            Repeater {
                model: power.choices
                delegate: Key {
                    required property var modelData
                    required property int index
                    label: modelData[0]
                    enabled: panel.has(modelData[1])
                    muted: !enabled
                    width: power.width / 2
                    leftAligned: true
                    keyboardFocus: !power.pending && index === power.keyboardIndex
                    onActivated: power.activateChoice(index)
                }
            }
        }
    }
    Column {
        anchors.centerIn: parent
        visible: !!power.pending
        width: power.width
        Text {
            width: parent.width
            height: 2 * panel.ui.control
            horizontalAlignment: Text.AlignHCenter
            color: panel.paletteData.fg
            font.family: panel.settings.mono
            font.pixelSize: panel.ui.type.action
            wrapMode: Text.WordWrap
            verticalAlignment: Text.AlignVCenter
            text: "Open apps will close. Unsaved work may be lost."
        }
        Row {
            Key {
                label: "Cancel"
                width: power.width / 2
                keyboardFocus: !!power.pending && power.keyboardIndex === 0
                onActivated: power.activateConfirmation(false)
            }
            Key {
                label: power.choices.find(c => c[1] === power.pending)?.[0] ?? ""
                width: power.width / 2
                enabled: !!power.pending && !guard.running
                muted: !enabled
                keyboardFocus: !!power.pending && power.keyboardIndex === 1
                onActivated: power.activateConfirmation(true)
            }
        }
    }
    // Power off and its confirmation occupy the same cell. Ignore a second tap.
    onPendingChanged: {
        if (pending) {
            keyboardIndex = 0
            guard.restart()
        } else if (pendingIndex >= 0) {
            keyboardIndex = pendingIndex
            pendingIndex = -1
        }
    }
    Timer { id: guard; interval: 650 }
    Timer { running: !!power.pending; interval: 10000; onTriggered: power.pending = "" }
}
