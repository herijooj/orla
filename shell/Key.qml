import QtQuick

Rectangle {
    id: key
    required property string label
    property string accessibleLabel: label
    property bool selected: false
    property bool muted: false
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
    readonly property bool inverted: selected !== touch.pressed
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
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        pressAndHoldInterval: 650
        onPressAndHold: key.held()
        onClicked: mouse => mouse.button === Qt.RightButton ? key.held() : key.activated()
    }
}
