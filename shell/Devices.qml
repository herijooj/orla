import QtQuick
import Quickshell.Bluetooth
import Quickshell.Io

Picker {
    id: devices
    title: message
    advanced: "bluetooth"
    emptyText: !adapter ? "No Bluetooth adapter · try Advanced"
        : !adapter.enabled ? "Bluetooth disabled"
        : adapter.discovering ? "Put your device in pairing mode…" : "No devices found"
    readonly property var adapter: Bluetooth.defaultAdapter
    property var scanAdapter: null
    property var details: null
    property bool confirmForget: false
    property string message: ""
    Timer { id: messageTimeout; interval: 6000; onTriggered: devices.message = "" }
    function showMessage(text) {
        message = text
        messageTimeout.restart()
    }

    function stopScan() {
        scanTimeout.stop()
        if (scanAdapter) scanAdapter.discovering = false
        scanAdapter = null
    }
    Component.onDestruction: stopScan()
    Timer { id: scanTimeout; interval: 30000; onTriggered: devices.stopScan() }
    Process {
        id: pairJob
        onExited: code => {
            if (code === 0) devices.message = ""
            else devices.showMessage(code === 1 ? "Pairing failed · retry or use Advanced for PINs"
                : "Paired · tap the device to retry connecting")
        }
    }
    Timer {
        id: connectTimeout
        interval: 15000
        property var device: null
        property bool connecting: false
        onTriggered: {
            if (!device || device.connected !== connecting)
                devices.showMessage(connecting ? "Could not connect · try again" : "Could not disconnect")
            else devices.message = ""
        }
    }
    function activate(device) {
        if (pairJob.running || connectTimeout.running) return
        confirmForget = false
        messageTimeout.stop()
        if (!device.paired) {
            message = "Pairing with " + device.name + "…"
            pairJob.command = panel.settings.commands.pairBluetooth.concat([device.address])
            pairJob.running = true
        } else {
            connectTimeout.device = device
            connectTimeout.connecting = !device.connected
            message = device.connected ? "Disconnecting…" : "Connecting…"
            device.connected = connectTimeout.connecting
            connectTimeout.restart()
        }
    }
    Connections {
        target: connectTimeout.device
        function onConnectedChanged() {
            if (connectTimeout.running && connectTimeout.device.connected === connectTimeout.connecting) {
                devices.message = ""
                connectTimeout.stop()
            }
        }
    }
    header: Column {
        width: devices.width
        Row {
            width: parent.width
            ControlTile {
                width: parent.width / 2; height: panel.ui.control
                icon: "󰂯"; title: "Bluetooth"
                active: devices.adapter?.enabled ?? false
                enabled: !!devices.adapter && !pairJob.running
                onActivated: {
                    devices.stopScan()
                    devices.details = null
                    devices.message = ""
                    devices.adapter.enabled = !devices.adapter.enabled
                }
            }
            Key {
                width: parent.width / 2
                label: devices.scanAdapter ? "Stop scanning" : "Scan for devices"
                enabled: !!devices.adapter?.enabled && !pairJob.running
                onActivated: {
                    if (devices.scanAdapter) devices.stopScan()
                    else {
                        devices.scanAdapter = devices.adapter
                        devices.scanAdapter.discovering = true
                        scanTimeout.restart()
                    }
                }
            }
        }
        Key {
            width: parent.width
            visible: !!devices.details?.paired
            label: (devices.confirmForget ? "Tap again to forget · " : "Forget · ") + (devices.details?.name ?? "")
            enabled: !pairJob.running && !connectTimeout.running
            onActivated: {
                if (devices.confirmForget) {
                    devices.details.forget()
                    devices.details = null
                    devices.confirmForget = false
                } else devices.confirmForget = true
            }
        }
    }
    entries: (adapter?.devices.values ?? [])
        .filter(device => device.paired || (scanAdapter && device.deviceName && !device.blocked))
        .sort((a, b) => Number(b.connected) - Number(a.connected) || Number(b.paired) - Number(a.paired)
            || a.name.localeCompare(b.name))
    entry: Row {
        id: row
        required property var modelData
        width: devices.width
        Key {
            width: row.width - (manage.visible ? manage.width : 0)
            selected: row.modelData.connected
            accessibleLabel: row.modelData.name + (row.modelData.connected ? ", connected, disconnect" : row.modelData.paired ? ", paired, connect" : ", pair")
                + (row.modelData.batteryAvailable ? ", battery " + Math.round(row.modelData.battery * 100) + "%" : "")
            label: row.modelData.name + (row.modelData.batteryAvailable ? "  ·  " + Math.round(row.modelData.battery * 100) + "%" : "")
                + (row.modelData.connected ? "  ·  Disconnect" : row.modelData.paired ? "  ·  Connect" : "  ·  Pair")
            enabled: !!devices.adapter?.enabled && !pairJob.running && !connectTimeout.running
            onActivated: devices.activate(row.modelData)
        }
        Key {
            id: manage
            width: 64
            visible: row.modelData.paired
            label: "⋯"
            accessibleLabel: "Manage " + row.modelData.name + (selected ? ", expanded" : ", collapsed")
            selected: devices.details === row.modelData
            onActivated: {
                devices.details = selected ? null : row.modelData
                devices.confirmForget = false
            }
        }
    }
}
