//@ pragma IconTheme MoreWaita
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.I3
import Quickshell.Wayland

PanelWindow {
    id: panel
    // Keep executable configuration out of QML. The launcher provides the
    // complete host profile; a user can override individual fields at runtime.
    FileView {
        id: profile
        blockLoading: true
        path: Quickshell.env("ORLA_PROFILE") || Qt.resolvedUrl("settings.json").toString()
    }
    FileView {
        id: custom
        blockLoading: true
        path: Quickshell.env("ORLA_CONFIG") || ""
        printErrors: false
    }
    readonly property var settings: {
        const base = JSON.parse(profile.text())
        if (!custom.path || !custom.text().trim()) return base
        try {
            const user = JSON.parse(custom.text())
            const colors = user.colors || {}
            return Object.assign({}, base, user, {
                commands: Object.assign({}, base.commands, user.commands),
                colors: {
                    dark: Object.assign({}, base.colors.dark, colors.dark),
                    light: Object.assign({}, base.colors.light, colors.light)
                }
            })
        } catch (err) {
            console.warn("Ignoring invalid Orla overrides:", err.message)
            return base
        }
    }
    FontLoader { source: panel.settings.fontFile ? "file://" + panel.settings.fontFile : "" }
    function has(action) { return !!settings.commands[action]?.length }
    readonly property bool lightTheme: theme.text().trim() === "light"
    readonly property var paletteData: settings.colors[lightTheme ? "light" : "dark"]
    readonly property int barHeight: 56
    property bool bluetoothTab: false
    readonly property DeviceState hardware: DeviceState {}
    readonly property bool inputPanel: menu === "Touchpad" || menu === "Keys"
    // All control pages share one frame. Only the content Loader changes.
    readonly property var routes: ({
        Settings: ["System", ""], Power: ["Session", "Settings"],
        Audio: ["Audio output", "Levels"], ConnectionsPanel: ["Connections", ""],
        Tools: ["Tools", "Settings"], Guide: ["Touch controls", "Settings"]
    })
    readonly property bool controlPage: !!routes[menu]
    readonly property bool leftPanel: menu === "Apps" || menu === "Overview"
    // Timer.restart() briefly clears running. Never hide the surface and
    // cancel a pointer grab just because its auto-hide timeout was renewed.
    property bool peeking: false
    readonly property bool revealed: (groups.empty && !isFullscreen) || peeking || menu !== ""
    readonly property int topHeight: revealed ? statusBar.toolbarHeight : 0
    readonly property int keyboardHeight: screen.width >= screen.height ? Math.round(screen.height * 0.30) : Math.round(screen.width * 0.272)
    readonly property int bottomInset: textEntry || oskVisible ? keyboardHeight : chromeVisible ? 88 : 0
    readonly property int menuWidth: Math.min(width, menu === "Apps" ? width : controlPage ? 560 : inputPanel ? 760 : 620)
    readonly property int panelHeight: Math.max(0, Math.min(screen.height - topHeight - bottomInset,
        menu === "Apps" ? screen.height : controlPage ? 560 : leftPanel ? 450 : inputPanel ? 286 : 352))
    // Keep the file alive when the drawer's Loader unloads.
    readonly property var favorites: pins.ids.slice()
    readonly property var dockIds: dock.groups.map(group => group.app?.id).filter(Boolean)
    readonly property string arrangement: pins.arrangement
    FileView {
        id: favoritesFile
        blockLoading: true
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/tablet-favorites.json"
        printErrors: false
        adapter: JsonAdapter {
            id: pins
            property list<string> ids: []
            property string arrangement: ""
        }
    }
    function toggleFavorite(id) {
        pins.ids = favorites.includes(id) ? favorites.filter(item => item !== id) : favorites.concat([id])
        favoritesFile.writeAdapter()
    }
    function reorderFavorite(id, target) {
        const order = favorites.slice()
        const from = order.indexOf(id), to = order.indexOf(target)
        if (from < 0 || to < 0 || from === to) return
        order.splice(from, 1)
        order.splice(to, 0, id)
        pins.ids = order
        favoritesFile.writeAdapter()
    }
    function saveArrangement(items) {
        pins.arrangement = JSON.stringify(items)
        favoritesFile.writeAdapter()
    }
    readonly property bool hasWindow: !groups.empty
    readonly property bool isFullscreen: !!ToplevelManager.activeToplevel?.fullscreen || groups.expandedId !== 0
    function restoreLayout() {
        if (groups.expandedId) sway("[con_id=" + groups.expandedId + "] fullscreen disable")
        else if (isFullscreen) sway("fullscreen disable")
    }
    function toggleExpand() {
        dismiss()
        if (isFullscreen) restoreLayout()
        else sway("fullscreen enable")
    }
    // Wayland reports individual fullscreen windows, not Sway container groups.
    // Track empty workspaces too, without refreshing on title updates.
    Process {
        id: groups
        property bool empty: false
        property double expandedId: 0
        property bool pending: false
        command: panel.settings.commands.tree
        function refresh() {
            if (running) pending = true
            else running = true
        }
        function inspect(root) {
            let vacant = false, active = 0
            function visit(node, inside) {
                const children = (node.nodes ?? []).concat(node.floating_nodes ?? [])
                if ((node.type === "con" || node.type === "floating_con") && node.fullscreen_mode)
                    inside = node.id
                if (node.type === "workspace" && node.focused && !children.length) vacant = true
                if (inside && node.focused) active = inside
                for (const child of children) visit(child, inside)
            }
            visit(root, 0)
            empty = vacant
            expandedId = active
        }
        stdout: StdioCollector { onStreamFinished: if (text) groups.inspect(JSON.parse(text)) }
        onExited: if (pending) { pending = false; Qt.callLater(refresh) }
    }
    I3IpcListener {
        subscriptions: ["window", "workspace"]
        onIpcEvent: event => {
            if (event.type === "subscribe") { groups.refresh(); return }
            if (event.type !== "window" && event.type !== "workspace") return
            const data = JSON.parse(event.data)
            if (["new", "focus", "close", "move", "empty", "init", "fullscreen_mode"].includes(data.change))
                groups.refresh()
        }
    }
    readonly property bool fitWorkspace: revealed && !inputPanel
    readonly property bool chromeVisible: revealed && (!inputPanel || !oskVisible)
    Timer { id: reveal; interval: panel.settings.revealMs ?? 5000; onTriggered: panel.peeking = false }
    function dismiss() { menu = ""; reveal.stop(); peeking = false }
    function showChrome() { peeking = true; reveal.restart() }
    function holdChrome(pressed) {
        if (pressed) reveal.stop()
        else if (peeking) reveal.restart()
    }
    property PanelWindow statusBar: PanelWindow {
        screen: panel.screen
        anchors { left: true; right: true; top: true }
        readonly property int toolbarHeight: strip.implicitHeight
        implicitHeight: panel.revealed ? toolbarHeight : 16
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        color: panel.revealed ? panel.paletteData.bg : "transparent"
        mask: Region { item: panel.revealed ? strip : corner }
        Bar { id: strip; anchors.fill: parent; visible: panel.revealed }
        MouseArea {
            id: corner
            anchors { top: parent.top; left: parent.left }
            width: 64; height: 16
            visible: !panel.revealed
            onPressed: panel.showChrome()
        }
    }
    property string menu: ""
    // Sway excludes Stevia's live keyboard zone for every overlay, including
    // a corner reveal with no menu. Input panels reserve their own space.
    anchors { left: true; right: true; bottom: true; top: panel.fitWorkspace }
    margins.top: fitWorkspace ? topHeight : 0
    readonly property bool textEntry: (menu === "ConnectionsPanel" && !!page.item?.enteringPassword)
        || (menu === "Apps" && !!page.item?.typing)
    // App text fields can raise the OSK independently of our menus. Poll
    // Stevia's D-Bus Visible property (same call tablet-input uses;
    // --auto-start=no so a stopped Stevia stays stopped). Quickshell
    // 0.3.2 has no DBusObject property watch and busctl monitor needs
    // eavesdropping (denied), so this poll stands until an upgrade.
    property bool oskVisible: false
    Timer {
        interval: 700; running: true; repeat: true; triggeredOnStart: true
        onTriggered: if (!oskPoll.running) oskPoll.running = true
    }
    Process {
        id: oskPoll
        command: ["busctl", "--user", "--timeout=2s", "--auto-start=no", "get-property", "sm.puri.OSK0", "/sm/puri/OSK0", "sm.puri.OSK0", "Visible"]
        stdout: StdioCollector { onStreamFinished: if (text) panel.oskVisible = text.includes("true") }
    }
    WlrLayershell.keyboardFocus: textEntry ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Stevia's OSK sits on the Top layer; while typing — or whenever
    // the OSK is up, e.g. the dock bar alone is shown over an app's
    // field — this panel must not float above it on Overlay, or the
    // drawer/dock covers the keys. Same-layer stacking then puts the
    // OSK, mapped after the panel drops, on top.
    WlrLayershell.layer: (textEntry || oskVisible) ? WlrLayer.Top : WlrLayer.Overlay
    // The virtual pointer needs to reach the app behind the touchpad.
    readonly property bool dismissOutside: menu !== "Touchpad" && (menu !== "" || (peeking && !groups.empty))
    implicitHeight: fitWorkspace ? 0 : inputPanel ? screen.height - topHeight : 1
    exclusiveZone: !isFullscreen && inputPanel ? panelHeight + bottomInset : 0
    color: menu === "Apps" ? paletteData.bg : "transparent"
    mask: Region {
        item: dock
        Region { item: backdrop; intersection: Intersection.Combine }
        Region { item: popup; intersection: Intersection.Combine }
    }
    onIsFullscreenChanged: {
        dismiss()
    }
    FileView {
        id: theme
        printErrors: false
        path: Quickshell.env("TABLET_THEME")
        watchChanges: true
        onFileChanged: reload()
    }
    function toggle(name) { menu = menu === name ? "" : name }
    function run(action, args = [], keep = false) {
        if (!has(action)) return
        const argv = settings.commands[action].concat(args)
        // Sway otherwise maps new windows behind the fullscreen container.
        if (["desktop", "desktopAction", "terminalRun", "terminal"].includes(action)) restoreLayout()
        if (!keep) dismiss()
        Quickshell.execDetached(argv)
    }
    function sway(command) { I3.dispatch(command) }
    IpcHandler {
        target: "tablet"
        function apps(): void { panel.toggle("Apps") }
        function settings(): void { panel.toggle("Settings") }
        function overview(): void { panel.toggle("Overview") }
        function dismiss(): void { panel.dismiss() }
    }
    MouseArea {
        id: backdrop
        width: panel.dismissOutside ? parent.width : 0
        height: parent.height
        enabled: panel.dismissOutside
        acceptedButtons: Qt.AllButtons
        onClicked: mouse => {
            for (const item of [popup, dock]) {
                if (item.visible && item.contains(item.mapFromItem(backdrop, mouse.x, mouse.y))) return
            }
            panel.dismiss()
        }
    }
    Rectangle {
        id: popup
        y: panel.inputPanel ? parent.height - height - panel.bottomInset : 0
        x: panel.menu === "Levels" ? Math.round((panel.width - width) / 2) : panel.leftPanel ? 0 : panel.width - width
        width: panel.menu ? panel.menuWidth : 0
        height: !panel.menu ? 0 : panel.menu === "Levels" ? 2 * panel.barHeight + 2 : panel.inputPanel ? panel.panelHeight
            : Math.max(0, Math.min(parent.height - 88, panel.menu === "Apps" ? parent.height : panel.panelHeight))
        visible: panel.menu !== ""
        color: panel.paletteData.bg
        clip: true
        border.color: panel.menu === "Apps" ? "transparent" : panel.paletteData.inactive
        PanelHeader {
            id: heading
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
            visible: panel.controlPage || panel.menu === "Overview"
            height: visible ? panel.barHeight : 0
            title: panel.routes[panel.menu]?.[0] ?? (panel.menu === "Apps" ? "Applications" : "Open windows")
            back: panel.routes[panel.menu]?.[1] ?? ""
        }
        Loader {
            id: page
            anchors { top: heading.bottom; bottom: footer.top; left: parent.left; right: parent.right; leftMargin: 1; rightMargin: 1 }
            clip: true
            source: panel.menu ? panel.menu + ".qml" : ""
        }
        Loader {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 1 }
            height: active ? 40 : 0
            active: panel.controlPage
            source: "MetricsFooter.qml"
        }
    }
    Dock {
        id: dock
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 10 }
        height: panel.chromeVisible ? 68 : 0
        visible: panel.chromeVisible
    }
}
