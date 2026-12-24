import QtQuick

Item {
    id: slider
    required property string label
    required property real value
    property bool audio: false
    property bool adjustable: true
    property bool iconToggle: false
    property bool iconSelected: false
    property string iconAccessibleLabel: ""
    property real preview: 0
    readonly property real shown: touch.pressed ? preview : value
    signal changed(real level)
    signal mute()
    Key {
        id: symbol
        width: 60; height: slider.height
        label: slider.label; size: panel.ui.type.glyph - 1
        selected: slider.iconSelected
        enabled: (slider.audio && slider.adjustable) || slider.iconToggle
        accessibleLabel: slider.iconAccessibleLabel || (slider.audio ? "Toggle mute" : "Brightness")
        onActivated: slider.mute()
    }
    MouseArea {
        id: touch
        anchors { left: symbol.right; right: percent.left; top: parent.top; bottom: parent.bottom }
        enabled: slider.adjustable
        function update(x) { slider.preview = Math.max(0, Math.min(1, x / width)) }
        onPressed: mouse => update(mouse.x)
        onPositionChanged: mouse => update(mouse.x)
        onReleased: slider.changed(slider.preview)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 16
            color: panel.paletteData.bg
            border.color: panel.paletteData.inactive
            Rectangle {
                width: Math.min(1, slider.shown) * parent.width
                height: parent.height
                color: panel.paletteData.focused
            }
        }
    }
    Key {
        id: percent
        anchors.right: parent.right
        width: 92; height: slider.height
        label: Math.round(slider.shown * 100) + "%" + (slider.audio ? " ›" : "")
        enabled: slider.audio
        accessibleLabel: slider.audio ? "Audio output, " + label : label
        onActivated: panel.menu = "Audio"
    }
}
