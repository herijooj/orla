import QtQuick

Rectangle {
    id: button
    required property bool volume
    readonly property var device: panel.hardware
    readonly property real value: volume ? (device.audio?.volume ?? 0) * 100 : device.brightness
    readonly property string icon: volume ? (device.audio?.muted ? "󰖁" : value > 50 ? "󰕾" : "󰖀")
        : device.automatic ? "󰃠" : "󰃟"
    enabled: volume ? !!device.audio : value >= 0
    color: touch.pressed ? panel.paletteData.focused : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: (volume ? "Volume " : "Brightness ") + readout.text
    Accessible.onPressAction: panel.toggle("Levels")
    Grid {
        readonly property bool compact: button.width < 80
        anchors.centerIn: parent
        columns: compact ? 1 : 2
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        spacing: compact ? 0 : 6
        opacity: button.enabled ? 1 : 0.5
        Text {
            text: button.icon
            font.family: panel.settings.mono; font.pixelSize: parent.compact ? 18 : 22
            color: readout.color
        }
        Text {
            id: readout
            text: button.enabled ? Math.round(button.value) + "%" : "—"
            font.family: panel.settings.mono; font.pixelSize: parent.compact ? 13 : 15
            color: touch.pressed ? panel.paletteData.bg : panel.paletteData.fg
        }
    }
    MouseArea {
        id: touch
        anchors.fill: parent
        property real startX
        property real startLevel
        property bool sliding: false
        property bool held: false
        pressAndHoldInterval: 650
        onPressed: mouse => {
            panel.holdChrome(true)
            startX = mouse.x; startLevel = button.value
            sliding = false; held = false
        }
        onPositionChanged: mouse => {
            if (!pressed || held) return
            const dx = mouse.x - startX
            if (Math.abs(dx) >= 8) sliding = true
            if (sliding) button.device.adjust(button.volume, startLevel + dx / 3)
        }
        onPressAndHold: {
            if (sliding) return
            held = true
            if (button.volume) button.device.toggleMute()
            else if (panel.has("autoBrightness")) button.device.toggle("autoBrightness")
        }
        onReleased: {
            panel.holdChrome(false)
            if (!held && !sliding) panel.toggle("Levels")
        }
        onCanceled: panel.holdChrome(false)
        onWheel: wheel => {
            button.device.adjust(button.volume, button.value + Math.sign(wheel.angleDelta.y) * 5)
            panel.showChrome()
        }
    }
}
