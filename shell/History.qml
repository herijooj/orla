import QtQuick

Item {
    ListView {
        id: messages
        anchors { top: parent.top; bottom: clear.top; left: parent.left; right: parent.right; margins: 12 }
        Component.onCompleted: forceActiveFocus()
        clip: true; spacing: panel.ui.gap + 4
        model: panel.alerts?.history ?? []
        delegate: NoticeText {
            required property var modelData
            width: messages.width
            notice: modelData
        }
    }
    Key {
        id: clear
        anchors.bottom: parent.bottom; width: parent.width
        label: messages.count ? "Clear history" : "No notifications"
        enabled: messages.count > 0
        onActivated: panel.alerts.history = []
    }
}
