import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Item {
    id: footer
    property real previousTotal: 0
    property real previousIdle: 0
    property string cpu: "…"
    property string memory: ""
    property string temperature: ""

    // FileViews exist only while the control center is visible. Sample CPU
    // deltas between ticks, without launching an interpreter or sleeping.
    FileView {
        id: stat
        path: "/proc/stat"
        preload: true
        onLoaded: {
            const counters = text().split("\n", 1)[0].trim().split(/\s+/).slice(1, 9).map(Number)
            if (counters.length !== 8) return
            const total = counters.reduce((sum, n) => sum + n, 0)
            const idle = counters[3] + counters[4]
            const delta = total - footer.previousTotal
            if (footer.previousTotal && delta > 0)
                footer.cpu = Math.round(100 * (1 - (idle - footer.previousIdle) / delta)) + "%"
            footer.previousTotal = total
            footer.previousIdle = idle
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
            if (total && available) footer.memory = `RAM ${((total - available) / 1048576).toFixed(1)}/${(total / 1048576).toFixed(1)} GiB`
        }
    }
    FileView {
        id: temp
        path: Quickshell.env("TABLET_CPU_TEMP") || ""
        preload: true
        onLoaded: if (text().trim()) footer.temperature = Math.round(Number(text()) / 1000) + "°C"
    }
    Timer {
        interval: footer.cpu === "…" ? 500 : 3000
        running: true; repeat: true
        onTriggered: {
            stat.reload()
            mem.reload()
            if (temp.path) temp.reload()
        }
    }
    Text {
        anchors.centerIn: parent
        color: panel.paletteData.fg
        font.family: panel.settings.mono
        font.pixelSize: panel.ui.type.secondary
        text: {
            const parts = ["CPU " + footer.cpu, footer.memory, footer.temperature].filter(Boolean)
            const battery = UPower.displayDevice
            if (battery?.isPresent) parts.push(Math.abs(battery.changeRate).toFixed(1) + " W")
            return parts.join("   ·   ")
        }
    }
}
