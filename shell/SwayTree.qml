import QtQuick
import Quickshell.Io
import Quickshell.I3

// One serialized Sway snapshot shared by shell consumers. Keep the original
// hierarchy as well as the small, immutable projection used by the overview.
Item {
    id: tree
    visible: false
    property var rawTree: null
    property var workspaces: emptyWorkspaces()
    property bool empty: false
    property double expandedId: 0
    property bool pending: false
    readonly property bool layoutOpen: panel.menu === "Overview" || panel.menu === "Arrange"

    function emptyRect() { return { x: 0, y: 0, width: 0, height: 0 } }
    function rect(value) {
        if (!value) return emptyRect()
        return { x: value.x ?? 0, y: value.y ?? 0,
            width: value.width ?? 0, height: value.height ?? 0 }
    }
    function emptyWorkspaces() {
        return [1, 2, 3, 4, 5].map(num => ({ num, active: false,
            rect: emptyRect(), windows: [] }))
    }
    function inspect(root) {
        const rows = emptyWorkspaces()
        let vacant = false, expanded = 0
        function visit(node, workspace, floating, fullscreen) {
            const children = (node.nodes ?? []).concat(node.floating_nodes ?? [])
            if (node.type === "workspace") {
                workspace = node.num >= 1 && node.num <= 5 ? rows[node.num - 1] : null
                if (workspace) {
                    workspace.rect = rect(node.rect)
                }
                if (node.focused && !children.length) vacant = true
            }
            if (workspace && node.focused) workspace.active = true
            floating = floating || node.type === "floating_con"
            if ((node.type === "con" || node.type === "floating_con") && node.fullscreen_mode)
                fullscreen = node.id
            if (fullscreen && node.focused) expanded = fullscreen
            // app_id and X11 window identify actual views rather than split containers.
            if (workspace && (node.app_id || node.window || (node.pid && !children.length))) {
                workspace.windows.push({ id: node.id, title: node.name || "Untitled",
                    appId: node.app_id || node.window_properties?.class || "",
                    focused: !!node.focused, floating: !!floating,
                    fullscreen: !!fullscreen, rect: rect(node.rect) })
            }
            for (const child of node.nodes ?? []) visit(child, workspace, floating, fullscreen)
            for (const child of node.floating_nodes ?? []) visit(child, workspace, true, fullscreen)
        }
        visit(root, null, false, 0)
        rawTree = root
        workspaces = rows
        empty = vacant
        expandedId = expanded
    }
    function refresh() {
        pending = true
        Qt.callLater(startSnapshot)
    }
    // Collapse event bursts into one request, plus one follow-up if Sway
    // changed while get_tree was running. Never read partial stdout.
    function startSnapshot() {
        if (!pending || snapshot.running) return
        pending = false
        snapshot.running = true
    }
    Process {
        id: snapshot
        command: panel.settings.commands.tree
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text) return
                try { tree.inspect(JSON.parse(text)) }
                catch (error) { console.warn("Invalid Sway tree:", error) }
            }
        }
        onExited: if (tree.pending) Qt.callLater(tree.startSnapshot)
    }
    I3IpcListener {
        subscriptions: ["window", "workspace", "output"]
        onIpcEvent: event => {
            if (event.type === "subscribe") { tree.refresh(); return }
            if (event.type === "output") { tree.refresh(); return }
            if (event.type !== "window" && event.type !== "workspace") return
            try {
                const change = JSON.parse(event.data).change
                if (change === "title" && !tree.layoutOpen) return
                // Other window/workspace changes can affect focus, geometry,
                // floating, fullscreen, or workspace membership.
                tree.refresh()
            } catch (error) { console.warn("Invalid Sway event:", error) }
        }
    }
    onLayoutOpenChanged: if (layoutOpen) refresh()
    Component.onCompleted: refresh()
}
