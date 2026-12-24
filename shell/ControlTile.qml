import QtQuick

Rectangle {
    id: tile
    required property string title
    required property string icon
    property bool active: false
    property string status: active ? "ON" : "OFF"
    signal activated()
    width: parent.width / 2
    height: parent.height / 4
    color: touch.pressed ? panel.paletteData.focused : "transparent"
    readonly property color ink: touch.pressed ? panel.paletteData.bg : panel.paletteData.fg
    Accessible.role: Accessible.Button
    Accessible.name: title + ", " + status
    Accessible.onPressAction: if (tile.enabled) tile.activated()
    Text {
        anchors { left: parent.left; leftMargin: panel.ui.gap * 2; verticalCenter: parent.verticalCenter }
        font.family: panel.settings.mono
        font.pixelSize: panel.compact ? 17 : 20
        text: tile.icon
        color: tile.ink
    }
    Text {
        anchors { left: parent.left; leftMargin: panel.compact ? 40 : 48; right: indicator.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
        font.family: panel.settings.mono
        font.pixelSize: panel.ui.type.action
        text: tile.title
        color: tile.ink
        elide: Text.ElideRight
    }
    Rectangle {
        id: indicator
        anchors { right: parent.right; rightMargin: panel.ui.gap; verticalCenter: parent.verticalCenter }
        width: panel.compact ? 38 : 44; height: panel.compact ? 20 : 24
        color: tile.active ? tile.ink : "transparent"
        Text {
            anchors.centerIn: parent
            font.family: panel.settings.mono
            font.pixelSize: tile.status === "›" ? panel.ui.type.glyph - 2 : panel.ui.type.body - 1
            text: tile.status
            color: !tile.active ? tile.ink : touch.pressed ? panel.paletteData.focused : panel.paletteData.bg
        }
    }
    MouseArea { id: touch; anchors.fill: parent; onClicked: tile.activated() }
}
