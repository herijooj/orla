import QtQuick

Item {
    id: header
    required property string title
    required property string back
    Key {
        id: previous
        width: header.back ? panel.ui.control : 0
        visible: !!header.back
        label: "‹"; size: panel.ui.type.glyph
        accessibleLabel: "Back"
        onActivated: panel.menu = header.back
    }
    Text {
        anchors { left: previous.right; leftMargin: panel.ui.gap * 2; verticalCenter: parent.verticalCenter }
        font.family: panel.settings.mono
        font.pixelSize: panel.ui.type.title
        color: panel.paletteData.fg
        text: header.title
    }
    Key {
        anchors.right: closeButton.left
        visible: panel.menu === "Settings"
        width: panel.ui.control
        label: "⏻"; size: panel.ui.type.glyph
        accessibleLabel: "Session actions"
        onActivated: panel.menu = "Power"
    }
    Key {
        id: closeButton
        anchors.right: parent.right
        width: panel.ui.control
        label: "×"; size: panel.ui.type.glyph
        accessibleLabel: "Close panel"
        onActivated: panel.menu = ""
    }
}
