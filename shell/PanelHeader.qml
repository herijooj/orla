import QtQuick

Item {
    id: header
    required property string title
    required property string back
    Key {
        id: previous
        width: header.back ? panel.barHeight : 0
        visible: !!header.back
        label: "‹"; size: 24
        accessibleLabel: "Back"
        onActivated: panel.menu = header.back
    }
    Text {
        anchors { left: previous.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
        font.family: panel.settings.mono
        font.pixelSize: 18
        color: panel.paletteData.fg
        text: header.title
    }
    Key {
        anchors.right: closeButton.left
        visible: panel.menu === "Settings"
        width: panel.barHeight
        label: "⏻"; size: 24
        accessibleLabel: "Session actions"
        onActivated: panel.menu = "Power"
    }
    Key {
        id: closeButton
        anchors.right: parent.right
        width: panel.barHeight
        label: "×"; size: 24
        accessibleLabel: "Close panel"
        onActivated: panel.menu = ""
    }
}
