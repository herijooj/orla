import QtQuick

Item {
    id: picker
    property string title: ""
    required property string advanced
    required property string emptyText
    property alias entries: list.model
    property alias entry: list.delegate
    property alias header: list.header
    property alias currentIndex: list.currentIndex
    property bool advancedKeyboardFocus: false
    function selectIndex(index) {
        if (index < 0 || index >= list.count) return
        list.currentIndex = index
        list.positionViewAtIndex(index, ListView.Visible)
    }
    Text {
        id: status
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: picker.title ? implicitHeight + 24 : 0
        visible: !!picker.title
        leftPadding: 12
        rightPadding: 12
        verticalAlignment: Text.AlignVCenter
        color: panel.paletteData.fg
        font.family: panel.settings.mono
        font.pixelSize: panel.ui.type.body
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        text: picker.title
    }
    ListView {
        id: list
        anchors { top: status.bottom; bottom: advancedButton.top; left: parent.left; right: parent.right }
        clip: true
        footer: Text {
            width: list.width
            height: !list.count ? implicitHeight + 24 : 0
            visible: !list.count
            leftPadding: 12
            rightPadding: 12
            verticalAlignment: Text.AlignVCenter
            color: panel.paletteData.fg
            font.family: panel.settings.mono
            font.pixelSize: panel.ui.type.body
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            text: picker.emptyText
        }
    }
    Key {
        id: advancedButton
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        label: "Advanced  ›"
        keyboardFocus: picker.advancedKeyboardFocus
        onActivated: panel.run(picker.advanced)
    }
}
