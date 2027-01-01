import QtQuick
import Quickshell.Services.Pipewire

Picker {
    id: audio
    implicitHeight: (2 + Math.max(1, entries.length)) * panel.ui.control
    focus: true
    advanced: "sound"
    emptyText: "No audio outputs"
    property int keyboardIndex: 0
    readonly property var source: Pipewire.defaultAudioSource
    function moveKeyboard(delta) {
        const count = entries.length + 2
        keyboardIndex = (keyboardIndex + delta + count) % count
    }
    function syncList() {
        if (keyboardIndex > 0 && keyboardIndex <= entries.length)
            selectIndex(keyboardIndex - 1)
    }
    function toggleMicrophone() {
        if (source?.audio) source.audio.muted = !source.audio.muted
    }
    function selectOutput(node) {
        if (node) Pipewire.preferredDefaultAudioSink = node
    }
    function activateCurrent() {
        if (keyboardIndex === 0) toggleMicrophone()
        else if (keyboardIndex <= entries.length) selectOutput(entries[keyboardIndex - 1])
        else panel.run(advanced)
    }
    function handleEscape() { panel.dismiss() }
    onKeyboardIndexChanged: syncList()
    onEntriesChanged: {
        const count = entries.length + 2
        if (keyboardIndex >= count) keyboardIndex = count - 1
        syncList()
    }
    Component.onCompleted: {
        forceActiveFocus()
        keyboardIndex = entries.length ? Math.max(0, entries.indexOf(Pipewire.defaultAudioSink)) + 1 : 0
        syncList()
    }
    Keys.onLeftPressed: event => { event.accepted = true; moveKeyboard(-1) }
    Keys.onUpPressed: event => { event.accepted = true; moveKeyboard(-1) }
    Keys.onRightPressed: event => { event.accepted = true; moveKeyboard(1) }
    Keys.onDownPressed: event => { event.accepted = true; moveKeyboard(1) }
    Keys.onReturnPressed: event => { event.accepted = true; activateCurrent() }
    Keys.onEnterPressed: event => { event.accepted = true; activateCurrent() }
    Keys.onSpacePressed: event => { event.accepted = true; activateCurrent() }
    Keys.onEscapePressed: event => { event.accepted = true; handleEscape() }
    PwObjectTracker { objects: audio.source ? [audio.source] : [] }
    header: Rectangle {
        width: audio.width; height: panel.ui.control
        color: "transparent"
        border.width: audio.keyboardIndex === 0 ? 2 : 0
        border.color: panel.paletteData.focused
        ControlTile {
            width: parent.width; height: parent.height
            title: "Microphone"
            icon: active ? "󰍬" : "󰍭"
            active: enabled && !audio.source.audio.muted
            enabled: !!audio.source?.audio
            onActivated: audio.toggleMicrophone()
        }
    }
    entries: Pipewire.nodes.values.filter(node => node.isSink && !node.isStream && node.audio)
    advancedKeyboardFocus: audio.keyboardIndex === entries.length + 1
    entry: Key {
        required property var modelData
        required property int index
        width: audio.width
        leftAligned: true
        label: modelData.description || modelData.name
        selected: Pipewire.defaultAudioSink === modelData
        keyboardFocus: audio.keyboardIndex === index + 1
        accessibleLabel: label + (selected ? ", selected audio output" : ", audio output")
        onActivated: audio.selectOutput(modelData)
    }
}
