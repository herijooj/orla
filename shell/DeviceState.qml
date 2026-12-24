import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Bluetooth

Item {
    id: state
    readonly property int currentProfile: !panel.has("cycleProfile") ? PowerProfiles.profile
        : flags.includes("power-saver") ? PowerProfile.PowerSaver
        : flags.includes("performance") ? PowerProfile.Performance : PowerProfile.Balanced
    readonly property string profileName: currentProfile === PowerProfile.PowerSaver ? "Power saver"
        : currentProfile === PowerProfile.Performance ? "Performance" : "Balanced"
    readonly property string profileIcon: currentProfile === PowerProfile.PowerSaver ? "󰌪"
        : currentProfile === PowerProfile.Performance ? "󱓞" : "󰾅"
    function cycleProfile() {
        if (panel.has("cycleProfile")) { toggle("cycleProfile"); return }
        if (PowerProfiles.profile === PowerProfile.PowerSaver) PowerProfiles.profile = PowerProfile.Balanced
        else if (PowerProfiles.profile === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile)
            PowerProfiles.profile = PowerProfile.Performance
        else PowerProfiles.profile = PowerProfile.PowerSaver
    }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null
    PwObjectTracker { objects: state.sink ? [state.sink] : [] }
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool connected: adapter?.devices.values.some(d => d.connected) ?? false
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi)
    readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property string wifiIcon: !Networking.wifiEnabled ? "󰖪" : !network ? "󰤭"
        : ["󰤟", "󰤢", "󰤥", "󰤨"][Math.min(3, Math.floor(network.signalStrength * 4))]
    property var flags: []
    property int brightness: -1
    readonly property bool automatic: flags.includes("auto-brightness")
    function toggle(action) {
        panel.run(action, [], true)
        refresh.restart()
    }
    function toggleMute() { if (audio) audio.muted = !audio.muted }
    function adjust(volume, percent) {
        if (volume) {
            if (audio) audio.volume = Math.min(100, Math.max(0, percent)) / 100
            return
        }
        if (brightness < 0) return
        if (automatic) {
            flags = flags.filter(flag => flag !== "auto-brightness")
            toggle("autoBrightness")
        }
        brightness = Math.min(100, Math.max(5, Math.round(percent)))
        pending = true
        if (!flush.running) flush.start()
    }
    // Coalesce pointer events and serialize brightnessctl so an older write
    // can never arrive after the final finger position.
    property bool pending: false
    Process {
        id: writer
        onExited: {
            if (state.pending) flush.restart()
            else refresh.restart()
        }
    }
    Timer {
        id: flush; interval: 55
        onTriggered: {
            if (writer.running || !state.pending) return
            state.pending = false
            writer.exec(panel.settings.commands.backlight.concat([state.brightness + "%"]))
        }
    }
    Process {
        id: status
        command: panel.settings.commands.status
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                const level = parseInt(lines[0])
                if (!state.pending && !writer.running) {
                    state.brightness = Number.isFinite(level) ? level : -1
                    state.flags = lines.filter(line => line && !line.endsWith("%"))
                }
            }
        }
    }
    function update() { if (!status.running) status.running = true }
    Timer { id: refresh; interval: 400; onTriggered: state.update() }
    Timer { running: panel.barVisible; triggeredOnStart: true; repeat: true; interval: 8000; onTriggered: state.update() }
}
