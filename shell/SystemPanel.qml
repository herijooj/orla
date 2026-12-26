import QtQuick
import Quickshell.Io

Flickable {
    id: dashboard
    implicitHeight: actions.implicitHeight
    contentHeight: actions.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    property string vpn: "Checking…"
    Process {
        id: tailscale
        command: panel.settings.commands.vpnStatus ?? []
        running: panel.has("vpnStatus")
        stdout: StdioCollector { onStreamFinished: dashboard.vpn = text.trim() || "Unavailable" }
    }
    component Tile: Key { width: dashboard.width / 2; leftAligned: true; wrap: true }
    Grid {
        id: actions
        columns: 2
        Tile { label: "󰆓  Files / eject"; onActivated: panel.run("drives") }
        Tile { label: "󰍹  Displays"; onActivated: panel.run("displays") }
        Tile { visible: panel.has("vpnStatus"); label: "Tailscale · " + dashboard.vpn; onActivated: tailscale.running = true }
        Tile { visible: panel.has("connect"); label: "󰀲  KDE Connect"; onActivated: panel.run("connect") }
        Tile { label: "Tools  ›"; onActivated: panel.menu = "Tools" }
        Tile { label: "Controls  ›"; onActivated: panel.menu = "Guide" }
    }
}
