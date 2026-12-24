import QtQuick
import Quickshell.Io

Item {
    id: pad
    property bool dragging: false
    property bool precise: false
    Process {
        id: pointer
        command: panel.settings.commands.pointer
        running: true
        stdinEnabled: true
        onExited: pad.dragging = false
    }
    Component.onDestruction: if (pointer.running) pointer.write("quit\n")
    Rectangle {
        anchors { top: parent.top; bottom: controls.top; left: parent.left; right: parent.right; margins: 8 }
        color: "transparent"
        border.color: panel.paletteData.inactive
        Text {
            anchors.centerIn: parent
            color: panel.paletteData.fg
            font.family: panel.settings.mono
            opacity: 0.65
            text: !pointer.running ? "Pointer unavailable" : pad.dragging ? "Dragging" : ""
        }
        MultiPointTouchArea {
            anchors.fill: parent
            enabled: pointer.running
            mouseEnabled: false
            maximumTouchPoints: 1
            touchPoints: [TouchPoint { id: finger }]
            property real distance: 0
            onPressed: distance = 0
            onUpdated: {
                const dx = finger.x - finger.previousX
                const dy = finger.y - finger.previousY
                distance += Math.abs(dx) + Math.abs(dy)
                const gain = pad.precise ? 0.8 : 2.4
                if (distance > 5) pointer.write("move " + Math.round(dx * gain) + " " + Math.round(dy * gain) + "\n")
            }
            onReleased: if (distance <= 5 && !pad.dragging) pointer.write("left\n")
        }
    }
    Row {
        id: controls
        anchors.bottom: parent.bottom
        component Control: Key { width: pad.width / 7; enabled: pointer.running; muted: !enabled }
        Control { label: "Left"; accessibleLabel: "Left click"; onActivated: pointer.write("left\n") }
        Control { label: "Right"; accessibleLabel: "Right click"; onActivated: pointer.write("right\n") }
        Control {
            label: pad.dragging ? "Release" : "Drag"
            selected: pad.dragging
            onActivated: { pointer.write("drag\n"); pad.dragging = !pad.dragging }
        }
        Control { label: "↑"; size: panel.ui.type.glyph; accessibleLabel: "Scroll up"; onActivated: pointer.write("scroll -1\n") }
        Control { label: "↓"; size: panel.ui.type.glyph; accessibleLabel: "Scroll down"; onActivated: pointer.write("scroll 1\n") }
        Control { label: "Precision"; selected: pad.precise; onActivated: pad.precise = !pad.precise }
        Control { label: "Done"; enabled: true; onActivated: panel.menu = "" }
    }
}
