import QtQuick
import Quickshell.Services.Pipewire

Picker {
    id: audio
    title: "󰋋  Audio output"
    advanced: "sound"
    emptyText: "No audio outputs"
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: audio.source ? [audio.source] : [] }
    header: ControlTile {
        width: audio.width; height: panel.barHeight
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
        label: (Pipewire.defaultAudioSink === modelData ? "[x] " : "[ ] ") + (modelData.description || modelData.name)
        onActivated: Pipewire.preferredDefaultAudioSink = modelData
    }
}
