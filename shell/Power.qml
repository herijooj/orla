import QtQuick

Item {
    id: power
    property string pending: ""
    readonly property var choices: [
        ["󰌾  Lock", "lock"], ["󰤄  Suspend", "suspend"], ["󰒲  Hibernate", "hibernate"],
        ["󰍃  Log out", "logout"], ["󰜉  Restart", "restart"], ["⏻  Power off", "shutdown"]
    ]
    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width, 720)
        visible: !power.pending
        Grid {
            columns: 3
            Repeater {
                model: power.choices
                delegate: Key {
                    required property var modelData
                    required property int index
                    label: modelData[0]
                    width: Math.min(power.width, 720) / 3
                    height: 80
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
        width: Math.min(power.width, 460)
        Text {
            width: parent.width
            height: 76
            horizontalAlignment: Text.AlignHCenter
            color: panel.paletteData.fg
            font.family: panel.settings.mono
            font.pixelSize: panel.ui.type.action
            wrapMode: Text.WordWrap
            verticalAlignment: Text.AlignVCenter
            text: "Open apps will close. Unsaved work may be lost."
        }
        Row {
            Key { label: "Cancel"; width: power.width < 460 ? power.width / 2 : 230; selected: true; onActivated: power.pending = "" }
            Key {
                label: power.choices.find(c => c[1] === power.pending)?.[0] ?? ""
                width: Math.min(power.width, 460) / 2
                onActivated: panel.run(power.pending)
            }
        }
    }
    Timer { running: !!power.pending; interval: 10000; onTriggered: power.pending = "" }
}
