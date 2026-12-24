import QtQuick
import Quickshell.Networking

Item {
    id: wifi
    readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi)
    property var targetNetwork: null
    property var connecting: null
    property var details: null
    property bool confirmForget: false
    property string message: ""
    Timer { id: messageTimeout; interval: 6000; onTriggered: wifi.message = "" }
    function showMessage(text) {
        message = text
        messageTimeout.restart()
    }
    readonly property bool enteringPassword: !!targetNetwork
    Binding {
        target: wifi.device ?? null
        property: "scannerEnabled"
        value: true
        when: !!wifi.device && Networking.wifiEnabled
    }
    Connections {
        target: wifi.connecting
        function onConnectionFailed(reason) { wifi.showMessage("Could not connect · try again"); wifi.connecting = null }
        function onConnectedChanged() { if (wifi.connecting?.connected) { wifi.message = ""; wifi.connecting = null } }
    }
    Component.onDestruction: if (enteringPassword) panel.run("hideKeyboard", [], true)

    function join(network) {
        if (network.connected || network.stateChanging) return
        details = null
        confirmForget = false
        connecting = null
        messageTimeout.stop()
        message = ""
        if (network.known || [WifiSecurityType.Open, WifiSecurityType.Owe].includes(network.security)) {
            connecting = network
            showMessage("Connecting…")
            network.connect()
        }
        else if ([WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security)) {
            targetNetwork = network
            Qt.callLater(() => {
                if (!wifi.enteringPassword) return
                password.forceActiveFocus()
                panel.run("showKeyboard", [], true)
            })
        } else showMessage("Use Advanced for this security type")
    }
    function finish(submit) {
        if (submit && targetNetwork) {
            connecting = targetNetwork
            showMessage("Connecting…")
            targetNetwork.connectWithPsk(password.text)
        } else message = ""
        password.clear()
        targetNetwork = null
        panel.run("hideKeyboard", [], true)
    }
    Picker {
        id: networks
        anchors.fill: parent
        visible: !wifi.enteringPassword
        title: wifi.message
        advanced: "wifi"
        emptyText: !Networking.wifiEnabled ? "Wi-Fi disabled" : !wifi.device ? "No Wi-Fi adapter" : "Looking for networks…"
        header: Column {
            width: networks.width
            ControlTile {
                width: parent.width; height: panel.ui.control
                icon: "󰖩"; title: "Wi-Fi"
                active: Networking.wifiEnabled
                onActivated: {
                    wifi.details = null
                    wifi.message = ""
                    wifi.connecting = null
                    Networking.wifiEnabled = !Networking.wifiEnabled
                }
            }
            Row {
                width: parent.width
                visible: !!wifi.details && Networking.wifiEnabled
                Key {
                    width: parent.width / 2
                    label: "Disconnect · " + (wifi.details?.name ?? "")
                    enabled: !!wifi.details?.connected && !wifi.details?.stateChanging
                    onActivated: {
                        wifi.details.disconnect()
                        wifi.message = ""
                        wifi.connecting = null
                    }
                }
                Key {
                    width: parent.width / 2
                    label: (wifi.confirmForget ? "Tap again to forget · " : "Forget · ") + (wifi.details?.name ?? "")
                    enabled: !!wifi.details?.known && !wifi.details?.stateChanging
                    onActivated: {
                        if (wifi.confirmForget) {
                            wifi.details.forget()
                            wifi.details = null
                            wifi.confirmForget = false
                        } else wifi.confirmForget = true
                    }
                }
            }
        }
        entries: (wifi.device?.networks.values ?? []).slice().sort((a, b) => Number(b.connected) - Number(a.connected) || b.signalStrength - a.signalStrength)
        entry: Key {
            required property var modelData
            width: networks.width
            label: (modelData.known && !modelData.connected ? "󰓎  " : "") + modelData.name
                + "  ·  " + Math.round(modelData.signalStrength * 100) + "%"
                + ([WifiSecurityType.Open, WifiSecurityType.Owe].includes(modelData.security) ? "" : "  ·  Secured")
            selected: modelData.connected
            accessibleLabel: modelData.name + (modelData.connected ? ", connected" : ", not connected")
                + (modelData.known ? ", saved" : "") + ", signal " + Math.round(modelData.signalStrength * 100) + "%"
                + ([WifiSecurityType.Open, WifiSecurityType.Owe].includes(modelData.security) ? ", open" : ", secured")
            onActivated: {
                if (modelData.connected) {
                    wifi.details = modelData
                    wifi.confirmForget = false
                } else wifi.join(modelData)
            }
            onHeld: if (modelData.known) {
                wifi.details = wifi.details === modelData ? null : modelData
                wifi.confirmForget = false
            }
        }
    }
    Column {
        anchors.centerIn: parent
        visible: wifi.enteringPassword
        width: Math.min(650, wifi.width - 40)
        Text {
            width: parent.width; height: panel.ui.control
            leftPadding: 12
            verticalAlignment: Text.AlignVCenter
            color: panel.paletteData.fg
            font.family: panel.settings.mono
            font.pixelSize: panel.ui.type.action
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: "Password · " + (wifi.targetNetwork?.name ?? "")
        }
        Rectangle {
            width: parent.width; height: panel.ui.control
            color: panel.paletteData.bg
            border.color: panel.paletteData.fg
            TextInput {
                id: password
                Accessible.name: "Password for " + (wifi.targetNetwork?.name ?? "Wi-Fi")
                width: parent.width - 28
                anchors.centerIn: parent
                color: panel.paletteData.fg
                font.family: panel.settings.mono
                font.pixelSize: panel.ui.type.action
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                maximumLength: 64
                clip: true
                onAccepted: if (length >= 8) wifi.finish(true)
            }
        }
        Row {
            Key { width: parent.parent.width / 2; label: "Cancel"; onActivated: wifi.finish(false) }
            Key { width: parent.parent.width / 2; label: "Connect"; enabled: password.length >= 8; muted: !enabled; onActivated: wifi.finish(true) }
        }
    }
}
