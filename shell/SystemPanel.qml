import QtQuick
import Quickshell.Io

Grid {
    id: dashboard
    columns: 2
    property string vpn: "Checking…"
    Process {
        id: tailscale
        command: panel.settings.commands.vpnStatus ?? []
        running: panel.has("vpnStatus")
        stdout: StdioCollector { onStreamFinished: dashboard.vpn = text.trim() || "Unavailable" }
    }
    component Tile: Key { width: dashboard.width / 2; height: dashboard.height / 4; leftAligned: true }
    Tile { label: "󰍛  Processes"; onActivated: panel.run("monitor") }
    Tile { label: "󰋊  Disks"; onActivated: panel.run("disks") }
    Tile { label: "󰆓  Files / eject"; onActivated: panel.run("drives") }
    Tile { label: "󰍹  Displays"; onActivated: panel.run("displays") }
    Tile { visible: panel.has("vpnStatus"); label: "Tailscale · " + dashboard.vpn; onActivated: tailscale.running = true }
    Tile { visible: panel.has("connect"); label: "󰀲  KDE Connect"; onActivated: panel.run("connect") }
    Tile { label: "Tools  ›"; onActivated: panel.menu = "Tools" }
    Tile { label: "Touch controls  ›"; onActivated: panel.menu = "Guide" }
}
