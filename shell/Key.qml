import QtQuick

Rectangle {
    id: key
    required property string label
    property string accessibleLabel: label
    property bool selected: false
    property bool keyboardFocus: false
    property bool muted: false
    property bool holdOnly: false
    property bool clickOnly: false
    property bool leftAligned: false
    property bool wrap: false
    property int size: panel.ui.type.action
    signal activated()
    signal held()
    Accessible.role: Accessible.Button
    Accessible.name: accessibleLabel
    Accessible.onPressAction: if (key.enabled) key.activated()
    implicitHeight: panel.ui.control
    implicitWidth: 80
    readonly property bool inverted: (selected || keyboardFocus) !== touch.pressed
    color: inverted ? panel.paletteData.focused : "transparent"
    Text {
        anchors { left: parent.left; right: parent.right; margins: key.leftAligned ? panel.ui.gap : 3; verticalCenter: parent.verticalCenter }
        horizontalAlignment: key.leftAligned ? Text.AlignLeft : Text.AlignHCenter
        textFormat: Text.PlainText
        wrapMode: key.wrap ? Text.Wrap : Text.NoWrap
        maximumLineCount: key.wrap ? 2 : 1
        elide: Text.ElideRight
        text: key.label
        font.family: panel.settings.mono
        font.pixelSize: key.size
        color: key.inverted ? panel.paletteData.bg : panel.paletteData.fg
        opacity: key.muted && !key.inverted ? 0.65 : 1
    }
    MouseArea {
        id: touch
        anchors.fill: parent
        acceptedButtons: key.holdOnly || key.clickOnly ? Qt.LeftButton : Qt.LeftButton | Qt.RightButton
        onExited: if (key.holdOnly) holdTimer.stop()
        // Own hold timer instead of pressAndHold: synthesized touch presses
        // get stolen/cancelled by ancestor gesture areas before
        // pressAndHold can fire. A hold consumes the trailing click.
        property bool heldFired: false
        Timer {
            id: holdTimer
            interval: 650
            onTriggered: { touch.heldFired = true; key.held() }
        }
        onPressed: mouse => { if (!key.clickOnly && mouse.button === Qt.LeftButton) holdTimer.start() }
        onReleased: holdTimer.stop()
        onCanceled: { holdTimer.stop(); heldFired = false }
        onClicked: mouse => {
            if (heldFired) { heldFired = false; return }
            mouse.button === Qt.RightButton ? key.held() : key.activated()
        }
    }
}
