import QtQuick
import Quickshell.Io

Item {
    id: choices
    readonly property bool emoji: panel.menu === "Emoji"
    onEmojiChanged: field.clear()
    FileView {
        id: source
        path: choices.emoji ? panel.settings.emojiFile : ""
    }
    readonly property var rows: emoji ? source.text().split(/\r?\n/).filter(Boolean)
        : ["disable", "5 min", "10 min", "30 min", "infinite"]
    readonly property var matches: {
        const terms = field.text.toLowerCase().trim().split(/\s+/)
        return field.text ? rows.filter(row => terms.every(term => row.toLowerCase().includes(term))) : rows
    }
    function choose(row) {
        if (!row) return
        if (emoji) panel.run("copyEmoji", [row.split(" ")[0]])
        else panel.run("caffeineDuration", [row])
    }
    TextInput {
        id: field
        x: 16; width: parent.width - 32; height: panel.ui.searchField
        Component.onCompleted: forceActiveFocus()
        verticalAlignment: TextInput.AlignVCenter
        font.family: panel.settings.mono
        font.pixelSize: panel.ui.type.body
        color: panel.paletteData.fg
        clip: true
        Accessible.name: choices.emoji ? "Search emoji to copy" : "Filter durations"
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: field.Accessible.name + "…"; visible: !field.text
            font: field.font; color: field.color; opacity: 0.65
        }
        Keys.onDownPressed: results.incrementCurrentIndex()
        Keys.onUpPressed: results.decrementCurrentIndex()
        onAccepted: choices.choose(choices.matches[results.currentIndex])
    }
    ListView {
        id: results
        anchors { top: field.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
        clip: true
        model: choices.matches
        onModelChanged: currentIndex = 0
        delegate: Key {
            required property string modelData
            width: results.width; height: panel.ui.searchRow
            leftAligned: true; selected: ListView.isCurrentItem
            label: modelData
            onActivated: choices.choose(modelData)
        }
    }
}
