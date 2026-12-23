import QtQuick

Item {
    id: connections
    readonly property bool bluetooth: panel.bluetoothTab
    readonly property bool enteringPassword: content.item?.enteringPassword ?? false

    Row {
        id: tabs
        width: parent.width
        Key {
            width: tabs.width / 2
            label: "󰖩  Wi-Fi"
            selected: !connections.bluetooth
            onActivated: panel.bluetoothTab = false
        }
        Key {
            width: tabs.width / 2
            label: "󰂯  Bluetooth"
            selected: connections.bluetooth
            onActivated: panel.bluetoothTab = true
        }
    }
    Loader {
        id: content
        anchors { top: tabs.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
        sourceComponent: connections.bluetooth ? bluetoothPage : wifiPage
    }
    Component { id: wifiPage; Wifi {} }
    Component { id: bluetoothPage; Devices {} }
}
