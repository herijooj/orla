import QtQuick

Item {
    id: power
    implicitHeight: 3 * panel.ui.control
    property string pending: ""
    readonly property var choices: [
        ["󰌾  Lock", "lock"], ["󰤄  Suspend", "suspend"], ["󰒲  Hibernate", "hibernate"],
        ["󰍃  Log out", "logout"], ["󰜉  Restart", "restart"], ["⏻  Power off", "shutdown"]
    ]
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
                    width: power.width / 2
                    leftAligned: true
                    onActivated: {
                        if (index < 3) panel.run(modelData[1])
                        else power.pending = modelData[1]
                    }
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
            Key { label: "Cancel"; width: power.width / 2; selected: true; onActivated: power.pending = "" }
            Key {
                label: power.choices.find(c => c[1] === power.pending)?.[0] ?? ""
                width: power.width / 2
                enabled: !!power.pending && !guard.running
                muted: !enabled
                onActivated: panel.run(power.pending)
            }
        }
    }
    // Power off and its confirmation occupy the same cell. Ignore a second tap.
    onPendingChanged: if (pending) guard.restart()
    Timer { id: guard; interval: 650 }
    Timer { running: !!power.pending; interval: 10000; onTriggered: power.pending = "" }
}
