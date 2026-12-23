import QtQuick
import Quickshell.Io

Item {
    id: overview
    property var windows: []
    function collect(node, workspace, result) {
        if (node.type === "workspace") {
            if (node.name.startsWith("__")) return
            workspace = node.num
        }
        if (workspace > 0 && (node.pid || node.window)) {
            result.push({ workspace, id: node.id, title: node.name || "Untitled",
                focused: node.focused })
        }
        for (const child of (node.nodes || []).concat(node.floating_nodes || [])) collect(child, workspace, result)
    }
    Process {
        running: true
        command: panel.settings.commands.tree
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text) return
                const rows = []
                overview.collect(JSON.parse(text), 0, rows)
                overview.windows = rows.sort((a, b) => a.workspace - b.workspace)
            }
        }
    }
    GridView {
        id: grid
        anchors.fill: parent
        clip: true
        cellWidth: width
        cellHeight: panel.barHeight
        model: overview.windows
        delegate: Key {
            required property var modelData
            width: grid.cellWidth
            height: grid.cellHeight
            label: modelData.workspace + "  ·  " + modelData.title
            leftAligned: true
            selected: modelData.focused
            onActivated: {
                panel.sway("[con_id=" + modelData.id + "] focus")
                panel.menu = ""
            }
        }
    }
}
