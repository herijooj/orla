import QtQuick
import Quickshell.Services.Pipewire

Picker {
    id: audio
    implicitHeight: (2 + Math.max(1, entries.length)) * panel.ui.control
    advanced: "sound"
    emptyText: "No audio outputs"
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: audio.source ? [audio.source] : [] }
    header: ControlTile {
        width: audio.width; height: panel.ui.control
        title: "Microphone"
        icon: active ? "󰍬" : "󰍭"
        active: enabled && !audio.source.audio.muted
        enabled: !!audio.source?.audio
        onActivated: audio.source.audio.muted = !audio.source.audio.muted
    }
    entries: Pipewire.nodes.values.filter(node => node.isSink && !node.isStream && node.audio)
    entry: Key {
        required property var modelData
        width: audio.width
        leftAligned: true
        label: modelData.description || modelData.name
        selected: Pipewire.defaultAudioSink === modelData
        accessibleLabel: label + (selected ? ", selected audio output" : ", audio output")
        onActivated: Pipewire.preferredDefaultAudioSink = modelData
    }
}
