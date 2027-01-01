import QtQuick
import Quickshell.Io
import Quickshell.I3
import "SplitGeometry.js" as Geometry

// One serialized Sway snapshot shared by shell consumers. Keep the original
// hierarchy as well as the small, immutable projection used by the overview.
Item {
    id: tree
    visible: false
    property var rawTree: null
    property var workspaces: []
    property bool empty: false
    property double expandedId: 0
    property bool pending: false
    property var opening: null
    readonly property bool layoutOpen: panel.menu === "Overview"

    function emptyRect() { return { x: 0, y: 0, width: 0, height: 0 } }
    function rect(value) {
        if (!value) return emptyRect()
        return { x: value.x ?? 0, y: value.y ?? 0,
            width: value.width ?? 0, height: value.height ?? 0 }
    }
    function emptyWorkspaces(root) {
        // Renames during reorder can leave stale entries in I3.workspaces.
        // Size dynamic slots from the same snapshot as their previews.
        const count = panel.settings.dynamicWorkspaces
            ? Math.max(1, root.nodes.reduce((total, output) => total +
                (output.nodes ?? []).filter(ws => ws.type === "workspace" && ws.num >= 1 && ws.num <= 32).length, 0))
            : panel.workspaceCount
        return Array.from({length: count}, (_, index) => ({ num: index + 1, active: false,
            rect: emptyRect(), windows: [] }))
    }
    function inspect(root) {
        // An exclusive layer (including our menus) clears Sway's focused
        // flag. The focus stack still tracks the workspace and window below.
        // A snapshot can arrive after the menu closes, so use the snapshot's
        // own state rather than the current visibility of the shell.
        let leaf = root
        while (!leaf.focused && leaf.focus?.length) {
            // Moving a window can put its destination first in the output's
            // focus history even though Sway still displays the source.
            const next = leaf.type === "output" && leaf.current_workspace
                ? leaf.nodes.find(child => child.name === leaf.current_workspace)
                : (leaf.nodes ?? []).concat(leaf.floating_nodes ?? [])
                    .find(child => child.id === leaf.focus[0])
            if (!next) break
            leaf = next
        }
        if (leaf !== root) leaf.focused = true
        const rows = emptyWorkspaces(root)
        let vacant = false, expanded = 0
        function visit(node, workspace, floating, fullscreen) {
            const children = (node.nodes ?? []).concat(node.floating_nodes ?? [])
            if (node.type === "workspace") {
                workspace = node.num >= 1 && node.num <= rows.length ? rows[node.num - 1] : null
                if (workspace) {
                    workspace.rect = rect(node.rect)
                }
                if (node.focused && !children.length) vacant = true
            }
            if (workspace && node.focused) workspace.active = true
            floating = floating || node.type === "floating_con"
            if ((node.type === "con" || node.type === "floating_con") && node.fullscreen_mode)
                fullscreen = node.id
            if (fullscreen && workspace && !workspace.fullscreenId)
                workspace.fullscreenId = fullscreen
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
        // A layer-shell overlay can take keyboard focus without leaving
        // Sway fullscreen. Use the active workspace's container, not focus
        // alone, so an Orla return handle cannot disappear with that focus.
        const active = rows.find(row => row.active)
        if (active) expanded = active.fullscreenId ?? 0
        if (opening) {
            const current = rows.find(row => row.windows.some(w => w.id === opening.id))
            if (current) {
                const command = Geometry.autoSplit(root, opening.previous, current, opening.id)
                opening = null
                if (command) {
                    panel.sway(command)
                    regrouped.restart()
                }
            } else if (!pending) opening = null
        }
        rawTree = root
        empty = vacant
        expandedId = expanded
        // Publish last: workspace listeners read expandedId synchronously.
        workspaces = rows
    }
    Timer { id: regrouped; interval: 150; onTriggered: tree.refresh() }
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
        subscriptions: ["window", "workspace", "output", "binding", "tick"]
        onIpcEvent: event => {
            // Gesture bindings can send a tick without starting a Qt client.
            if (event.type === "tick") {
                if (JSON.parse(event.data).payload === "orla-apps") panel.toggle("Apps")
                return
            }
            // Sway emits the binding even for nop; skip spawning a qs client.
            if (event.type === "binding") {
                const command = JSON.parse(event.data).binding?.command
                if (command === "nop orla-toggle-chrome") panel.toggleChrome()
                else if (command === "nop orla-overview") panel.toggle("Overview")
                return
            }
            if (event.type === "subscribe") { tree.refresh(); return }
            if (event.type === "output") { tree.refresh(); return }
            if (event.type !== "window" && event.type !== "workspace") return
            try {
                const data = JSON.parse(event.data)
                const change = data.change
                if (event.type === "window" && change === "new" && panel.settings.autoSplit && data.container?.id)
                    tree.opening = { id: data.container.id, previous: tree.workspaces.find(row => row.active) }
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
