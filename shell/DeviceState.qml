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
                    state.unavailable = []
                    state.stale = !lines[0]
                }
            }
        }
    }
    readonly property bool useStream: Array.isArray(panel.settings.commands.statusStream) && panel.has("statusStream")
    property var unavailable: []
    property bool stale: true
    property double sequence: -1
    property int retries: 0
    property bool streaming: false
    property bool stopping: false

    function startStream() {
        if (!panel.barVisible || streaming) return
        if (status.running) { retry.restart(); return }
        sequence = -1
        streaming = true
        deadline.restart()
        stream.running = true
    }
    function failStream() {
        if (!streaming || stopping) return
        stale = true
        deadline.stop()
        // Wait for exited before handing ownership to the polling command.
        if (stream.running) {
            stopping = true
            stream.signal(9)
        } else disconnected() // including failure to exec
    }
    function disconnected() {
        if (!streaming) return
        deadline.stop()
        streaming = false
        stopping = false
        stale = true
        if (!panel.barVisible) return
        update()
        if (retries < 3) {
            retry.interval = 5000 * Math.pow(3, retries++)
            retry.restart()
        }
    }
    function strings(values) {
        return Array.isArray(values) && values.every(value => typeof value === "string")
    }
    function snapshot(line) {
        if (!streaming || stopping) return
        if (line.length > 65536) return failStream()
        let data
        try { data = JSON.parse(line) } catch (error) { return failStream() }
        if (data?.version !== 1 || !Number.isSafeInteger(data.sequence) || data.sequence < 0
            || !Number.isFinite(data.brightness) || !(data.brightness === -1 || (data.brightness >= 0 && data.brightness <= 100))
            || !strings(data.flags) || !strings(data.unavailable)) return failStream()
        if (data.sequence <= sequence) return
        unavailable = data.unavailable
        // Missing flags are not an observation that every switch is off.
        if (unavailable.includes("provider") || unavailable.includes("flags")) return failStream()
        sequence = data.sequence
        deadline.stop()
        stale = false
        if (!pending && !writer.running) {
            brightness = unavailable.includes("brightness") ? -1 : Math.round(data.brightness)
            flags = data.flags
        } else {
            // Preserve the optimistic manual override while writes drain.
            flags = data.flags.filter(flag => flag !== "auto-brightness")
        }
    }
    Process {
        id: stream
        command: panel.settings.commands.statusStream ?? []
        stdinEnabled: true
        onStarted: {
            write(panel.barVisible ? "visible\n" : "hidden\n")
            if (!panel.barVisible) deadline.stop()
        }
        stdout: SplitParser { onRead: line => state.snapshot(line) }
        onExited: state.disconnected()
    }
    // Only explicit requests require a reply; a quiet subscription is healthy.
    Timer { id: deadline; interval: 3000; onTriggered: state.failStream() }
    Timer { id: retry; onTriggered: state.startStream() }
    function visibilityChanged() {
        if (!useStream) return
        retry.stop()
        deadline.stop()
        retries = 0
        if (!streaming) {
            if (panel.barVisible) startStream()
        } else if (!stopping) {
            if (panel.barVisible) deadline.restart()
            if (stream.running) stream.write(panel.barVisible ? "visible\n" : "hidden\n")
        }
    }
    Component.onCompleted: visibilityChanged()
    Connections {
        target: panel
        function onBarVisibleChanged() { state.visibilityChanged() }
    }
    function update() {
        if (useStream && !panel.barVisible) return
        if (streaming) {
            if (!stopping && stream.running) {
                if (!deadline.running) deadline.start()
                stream.write("refresh\n")
            }
        } else if (!status.running && panel.has("status")) status.running = true
    }
    Timer { id: refresh; interval: 400; onTriggered: state.update() }
    Timer {
        running: panel.barVisible && !state.streaming
        triggeredOnStart: !state.useStream
        repeat: true; interval: 8000
        onTriggered: state.update()
    }
}
