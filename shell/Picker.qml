import QtQuick

Item {
    id: picker
    required property string title
    required property string advanced
    required property string emptyText
    property bool embedded: panel.menu === "ConnectionsPanel"
    property alias entries: list.model
    property alias entry: list.delegate
    property alias header: list.header
    Row {
        id: tabs
        Key { visible: picker.embedded; width: picker.width * 0.7; label: picker.title; leftAligned: true }
        Key { width: picker.width * (picker.embedded ? 0.3 : 1); label: "Advanced  ›"; onActivated: panel.run(picker.advanced) }
    }
    ListView {
        id: list
        anchors { top: tabs.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
        clip: true
        Text {
            anchors.centerIn: parent
            visible: !list.count
            color: panel.paletteData.fg
            font.family: panel.settings.mono
            text: picker.emptyText
        }
    }
}
