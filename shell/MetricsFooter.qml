import QtQuick
import Quickshell
import Quickshell.Io

Column {
    id: metrics
    property real previousTotal: 0
    property real previousIdle: 0
    property real cpu: -1
    property real memory: -1
    property real storage: -1
    property string usage: "…"
    property string temperature: ""
    property bool mounted: false

    FileView {
        id: stat
        path: "/proc/stat"
        preload: true
        onLoaded: {
            const counters = text().split("\n", 1)[0].trim().split(/\s+/).slice(1, 9).map(Number)
            if (counters.length !== 8) return
            const total = counters.reduce((sum, n) => sum + n, 0)
            const idle = counters[3] + counters[4]
            const delta = total - metrics.previousTotal
            if (metrics.previousTotal && delta > 0)
                metrics.cpu = 1 - (idle - metrics.previousIdle) / delta
            metrics.previousTotal = total
            metrics.previousIdle = idle
        }
    }
    FileView {
        id: mem
        path: "/proc/meminfo"
        preload: true
        onLoaded: {
            const data = text()
            const total = Number(data.match(/^MemTotal:\s+(\d+)/m)?.[1])
            const available = Number(data.match(/^MemAvailable:\s+(\d+)/m)?.[1])
            if (!total || !available) return
            metrics.memory = 1 - available / total
            metrics.usage = ((total - available) / 1048576).toFixed(1) + "/" + Math.round(total / 1048576) + "G"
        }
    }
    FileView {
        id: temp
        path: Quickshell.env("TABLET_CPU_TEMP") || ""
        preload: true
        onLoaded: if (text().trim()) metrics.temperature = Math.round(Number(text()) / 1000) + "°C"
    }
    FileView {
        id: mounts
        path: "/proc/self/mountinfo"
        preload: true
        onLoaded: metrics.mounted = text().split("\n").some(line => /^\/(run\/)?media\//.test(line.split(" ")[4]))
    }
    Process {
        id: disk
        command: ["df", "--output=pcent", "/"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/(\d+)%\s*$/)
                if (match) metrics.storage = Number(match[1]) / 100
            }
        }
    }
    Timer {
        interval: metrics.cpu < 0 ? 500 : 3000
        running: true; repeat: true
        onTriggered: {
            stat.reload()
            mem.reload()
            mounts.reload()
            if (temp.path) temp.reload()
        }
    }
    Timer { interval: 30000; running: true; repeat: true; onTriggered: disk.running = true }

    component Meter: Key {
        id: meter
        required property string title
        required property real fraction
        property string reading: fraction < 0 ? "…" : Math.round(fraction * 100) + "%"
        width: metrics.width; height: panel.compact ? 36 : 48
        label: ""; accessibleLabel: title + " " + reading
        readonly property color ink: inverted ? panel.paletteData.bg : panel.paletteData.fg
        Text {
            anchors { left: parent.left; leftMargin: panel.ui.gap * 2; verticalCenter: parent.verticalCenter }
            text: meter.title; color: meter.ink
            font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
        }
        Rectangle {
            anchors { left: parent.left; leftMargin: 92; right: parent.right; rightMargin: 108; verticalCenter: parent.verticalCenter }
            height: 2; color: panel.paletteData.inactive
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * Math.max(0, Math.min(1, meter.fraction))
                height: 6; color: meter.ink
            }
        }
        Text {
            anchors { right: parent.right; rightMargin: panel.ui.gap * 2; verticalCenter: parent.verticalCenter }
            text: meter.reading; color: meter.ink
            font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
        }
    }
    Meter {
        title: "CPU"; fraction: metrics.cpu
        reading: (metrics.temperature ? metrics.temperature + " " : "") + (fraction < 0 ? "…" : Math.round(fraction * 100) + "%")
        onActivated: panel.run("monitor")
    }
    Meter { title: "Memory"; fraction: metrics.memory; reading: metrics.usage; onActivated: panel.run("monitor") }
    Meter { title: "Storage"; fraction: metrics.storage; onActivated: panel.run("disks") }
    Key {
        visible: metrics.mounted && panel.has("drives")
        width: metrics.width; label: "Drives / eject  ›"
        onActivated: panel.run("drives")
    }
    Row {
        width: metrics.width
        Key { width: parent.width / 3; label: "Lock"; onActivated: panel.run("lock") }
        Key { width: parent.width / 3; label: "Sleep"; onActivated: panel.run("suspend") }
        Key {
            width: parent.width / 3; label: "⏻"; size: panel.ui.type.symbol
            accessibleLabel: "Session and power"; onActivated: panel.menu = "Power"
        }
    }
}
