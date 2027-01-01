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
    // Public installs opt in: never contend with an existing notification daemon.
    LazyLoader {
        id: notificationLoader
        active: panel.settings.notifications === true
        Alerts {}
    }
    readonly property var alerts: notificationLoader.item
    readonly property bool lightTheme: theme.text().trim() === "light"
    readonly property var paletteData: settings.colors[lightTheme ? "light" : "dark"]
    // One dimensional language for both inputs. "compact" keeps a keyboard
    // workstation lean; "touch" preserves >=48 px touch targets. Text sizes
    // follow home/profiles/typography.nix's calibrated scale.
    readonly property bool compact: settings.density === "compact"
    readonly property bool hideEmptyWorkspaces: settings.hideEmptyWorkspaces ?? false
    readonly property var ui: {
        const c = compact
        return {
            row: c ? 30 : 48,
            control: c ? 40 : 56,
            tile: c ? 48 : 64,
            tileHeight: c ? 44 : 60,
            tileIcon: c ? 34 : 46,
            tilePad: c ? 6 : 8,
            tileRadius: c ? 12 : 16,
            dockHeight: c ? 44 : 60,
            searchField: c ? 40 : 48,
            searchRow: c ? 36 : 42,
            appsTile: c ? 120 : 148,
            appsIcon: c ? 56 : 72,
            appsColumn: c ? 128 : 150,
            appsCaption: c ? 14 : 15,
            listRow: c ? 44 : 56,
            frame: c ? 480 : 560,
            gap: c ? 8 : 12,
            type: {
                secondary: c ? 12 : 13,
                body: c ? 14 : 15,
                action: c ? 14 : 16,
                title: c ? 16 : 18,
                symbol: c ? 19 : 22,
                glyph: c ? 20 : 24
            }
        }
    }
    // Accept older profiles, but choose layout and capabilities independently.
    readonly property bool virtualInput: settings.virtualInput ?? !settings.desktopMode
    readonly property int rowHeight: settings.rowHeight ?? ui.row
    readonly property int workspaceCount: {
        const base = Math.max(1, settings.workspaceCount ?? 5)
        // Dynamic workspaces (hosts running sway-workspace-manager): slots
        // are positions 1..N of the occupied workspaces, not fixed numbers
        // up to a configured maximum. Ignore scratchpads and sparse,
        // high-numbered utility workspaces.
        if (settings.dynamicWorkspaces)
            return Math.max(1, workspaceTree?.workspaces.length ?? 0)
        if (!(settings.extraWorkspaces ?? settings.desktopMode)) return base
        return I3.workspaces.values.reduce((n, ws) => ws.num <= 32 ? Math.max(n, ws.num) : n, base)
    }
    onWorkspaceCountChanged: if (!settings.dynamicWorkspaces && workspaceTree) workspaceTree.refresh()
    readonly property bool barVisible: revealed
    property bool bluetoothTab: false
    readonly property DeviceState hardware: DeviceState {}
    readonly property bool inputPanel: menu === "Touchpad" || menu === "Keys"
    readonly property bool machineCorner: menu === "Settings"
    readonly property bool actionGrid: ["Power", "SystemPanel", "Tools"].includes(menu)
    readonly property bool fitContent: machineCorner || actionGrid || menu === "Audio"
    readonly property var routes: ({
        Settings: ["System", ""], Power: ["Session", "Settings"],
        Emoji: ["Copy emoji", ""], Caffeine: ["Keep awake", ""], History: ["Notifications", ""],
        Audio: ["Audio output", "Levels"], ConnectionsPanel: ["Connections", ""],
        SystemPanel: ["Utilities", "Settings"], Tools: ["Tools", "SystemPanel"], Guide: ["Controls", "SystemPanel"]
    })
    readonly property bool controlPage: !!routes[menu]
    readonly property bool leftPanel: menu === "Apps" || menu === "Overview"
    // Once revealed, the bar and dock stay until explicitly dismissed.
    property bool peeking: false
    property bool keyboardPeek: false
    readonly property string revealMode: settings.revealMode ?? "corner"
    readonly property bool pillVisible: revealMode === "pill" && !revealed && !isFullscreen && !oskVisible
    readonly property bool revealed: (workspaceTree.empty && !isFullscreen) || peeking || menu !== ""
    readonly property int topHeight: barVisible ? statusBar.toolbarHeight : 0
    readonly property int keyboardHeight: screen.width >= screen.height ? Math.round(screen.height * 0.30) : Math.round(screen.width * 0.272)
    readonly property int bottomInset: (virtualInput && textEntry) || oskVisible ? keyboardHeight : chromeVisible ? ui.dockHeight : 0
    readonly property int cornerWidth: compact ? 304 : 352
    readonly property int menuWidth: Math.min(width, leftPanel ? width : (machineCorner || menu === "History") ? cornerWidth : actionGrid ? (compact ? 352 : 400) : controlPage ? ui.frame : inputPanel ? (compact ? 640 : 760) : (compact ? 540 : 620))
    readonly property int panelHeight: Math.max(0, Math.min(screen.height - topHeight - bottomInset,
        leftPanel ? screen.height : controlPage ? ui.frame : inputPanel ? (compact ? 260 : 286) : (compact ? 300 : 352)))
    // Keep the file alive when the drawer's Loader unloads.
    readonly property var favorites: pins.ids.slice()
    readonly property var dockIds: dock.item?.groups.map(group => group.app?.id).filter(Boolean) ?? []
    // Running-only ordering is session state, not part of the dock's view.
    property var dockSessionOrder: []
    readonly property string arrangement: pins.arrangement
    FileView {
        id: favoritesFile
        blockLoading: true
        blockWrites: true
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
    readonly property bool hasWindow: !workspaceTree.empty
    readonly property bool isFullscreen: !!ToplevelManager.activeToplevel?.fullscreen || workspaceTree.expandedId !== 0
    function restoreLayout() {
        if (workspaceTree.expandedId) sway("[con_id=" + workspaceTree.expandedId + "] fullscreen disable")
        else if (isFullscreen) sway("fullscreen disable")
    }
    function toggleExpand() {
        dismiss()
        if (isFullscreen) restoreLayout()
        else sway("fullscreen enable")
    }
    readonly property SwayTree workspaceTree: SwayTree {}
    // The corner and split handles have independent surfaces. Touch profiles
    // can release the full overlay too, while keeping their controls loaded.
    visible: revealed || !(settings.unmapIdleOverlay ?? !virtualInput)
    readonly property bool fitWorkspace: !inputPanel
    readonly property bool chromeVisible: revealed && (!inputPanel || !oskVisible)
    function dismiss() { menu = ""; peeking = false; keyboardPeek = false; searchSeed = ""; splits.close() }
    SplitHandles { id: splits }
    function showChrome() { keyboardPeek = false; menu = ""; searchSeed = ""; peeking = true; keyCapture.forceActiveFocus() }
    function toggleChrome() {
        if (peeking || menu !== "") dismiss()
        else showChrome()
    }
    component ChromeLoader: Loader {
        // Touch keeps chrome warm. Desktop unloads after the current input
        // handler: a button may dismiss the panel before finishing its action.
        required property bool shown
        required property bool keepWarm
        readonly property bool wanted: keepWarm || shown
        active: false
        visible: shown
        function releaseIfHidden() { if (!wanted) active = false }
        function sync() {
            if (wanted) active = true
            else Qt.callLater(releaseIfHidden)
        }
        onWantedChanged: sync()
        Component.onCompleted: sync()
    }
    // A separate small surface leaves the rest of the edge with the app.
    property PanelWindow revealPill: PanelWindow {
        screen: panel.screen
        visible: panel.pillVisible
        anchors.bottom: true
        implicitWidth: 112
        implicitHeight: 10
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        color: "transparent"
        Rectangle {
            anchors.centerIn: parent
            width: 88; height: 4; radius: 2
            color: "#dadada"
            border.color: "#555555"
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
            property real startY: 0
            onPressed: mouse => startY = mouse.y
            onPositionChanged: mouse => {
                if (pressed && startY - mouse.y >= 24) panel.showChrome()
            }
        }
    }
    property PanelWindow statusBar: PanelWindow {
        // Keep a configured layer while split handles settle, but never
        // intercept the top edge unless a bar or corner is actually shown.
        visible: panel.barVisible || panel.revealMode === "corner" || splits.lines.length > 0
        screen: panel.screen
        anchors { left: true; right: true; top: true }
        readonly property int toolbarHeight: strip.item?.implicitHeight ?? panel.rowHeight
        implicitHeight: toolbarHeight
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        color: panel.barVisible ? panel.paletteData.bg : "transparent"
        mask: Region { item: panel.barVisible ? strip : corner }
        ChromeLoader {
            id: strip
            // The layer spans the output. An unmapped layer can report a
            // provisional width and make Bar briefly request a second row,
            // changing the workspace overlay's margin during reveal.
            width: panel.screen.width
            height: parent.height
            shown: panel.barVisible
            keepWarm: panel.virtualInput
            source: "Bar.qml"
        }
        MouseArea {
            id: corner
            anchors { top: parent.top; left: parent.left }
            width: panel.revealMode === "corner" ? 64 : 0; height: 16
            visible: !panel.barVisible && panel.revealMode === "corner"
            onPressed: panel.showChrome()
        }
    }
    property string menu: ""
    property string searchSeed: ""
    // Sway excludes Stevia's live keyboard zone for every overlay, including
    // a corner reveal with no menu. Input panels reserve their own space.
    anchors { left: true; right: true; bottom: true; top: panel.fitWorkspace }
    margins.top: fitWorkspace ? statusBar.toolbarHeight : 0
    readonly property bool textEntry: (["Search", "Emoji", "Caffeine"].includes(menu) && virtualInput) || (menu === "ConnectionsPanel" && !!page.item?.enteringPassword)
        || (menu === "Apps" && !!page.item?.typing)
    // gdbus subscribes to ordinary signals, not privileged bus monitoring.
    // Treat owner and property notifications as invalidations: read the
    // actual boolean rather than parsing localized monitor output.
    readonly property bool watchOsk: virtualInput && (revealMode === "pill" || peeking || menu !== "")
    readonly property bool oskVisible: watchOsk && oskPoll.detected
    Process {
        id: oskMonitor
        property bool ready: false
        command: panel.settings.commands.oskMonitor ?? []
        running: panel.virtualInput && panel.has("oskMonitor")
        stdout: SplitParser {
            onRead: line => {
                oskMonitor.ready = true
                oskPoll.request()
            }
        }
        onExited: ready = false
    }
    // Older profiles and failed monitors retain the original polling path.
    Timer {
        interval: 700; running: panel.watchOsk && !oskMonitor.ready; repeat: true; triggeredOnStart: true
        onTriggered: oskPoll.request()
    }
    Process {
        id: oskPoll
        property bool detected: false
        property bool pending: false
        function request() {
            if (running) pending = true
            else running = true
        }
        onExited: if (pending) {
            pending = false
            Qt.callLater(oskPoll.request)
        }
        command: ["busctl", "--user", "--timeout=2s", "--auto-start=no", "get-property", "sm.puri.OSK0", "/sm/puri/OSK0", "sm.puri.OSK0", "Visible"]
        stdout: StdioCollector { onStreamFinished: oskPoll.detected = text.trim() === "b true" }
    }
    // Explicitly revealed chrome captures printable keys to open Search.
    // Automatic chrome on an empty workspace and virtual input panels leave
    // keyboard focus with the application below.
    readonly property bool menuFocus: !inputPanel && (menu !== "" || (peeking && !keyboardPeek))
    WlrLayershell.keyboardFocus: menuFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Item {
        id: keyCapture
        anchors.fill: parent
        focus: panel.peeking && panel.menu === ""
        Keys.onPressed: event => {
            if (!panel.peeking || panel.menu !== "") return
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
            if (!event.text || !event.text.trim() || ["\b", "\r", "\n", "\t", "\u001b"].includes(event.text)) return
            panel.searchSeed = event.text
            panel.menu = "Search"
            event.accepted = true
        }
    }
    Shortcut {
        sequence: "Escape"
        enabled: panel.menuFocus
        onActivated: {
            if (page.item?.handleEscape) page.item.handleEscape()
            else panel.dismiss()
        }
    }
    // Stevia's OSK sits on the Top layer; while typing — or whenever
    // the OSK is up, e.g. the dock bar alone is shown over an app's
    // field — this panel must not float above it on Overlay, or the
    // drawer/dock covers the keys. Same-layer stacking then puts the
    // OSK, mapped after the panel drops, on top.
    // Fullscreen hides Top surfaces even if Stevia still reports Visible.
    // Keep the dock and menus on Overlay alongside the reveal corner there.
    WlrLayershell.layer: !isFullscreen && (textEntry || oskVisible) ? WlrLayer.Top : WlrLayer.Overlay
    // The virtual pointer needs to reach the app behind the touchpad.
    readonly property bool dismissOutside: menu !== "Touchpad" && (menu !== "" || (peeking && !workspaceTree.empty))
    implicitHeight: fitWorkspace ? 0 : screen.height - topHeight
    exclusiveZone: !isFullscreen && inputPanel ? panelHeight + bottomInset : 0
    color: menu === "Apps" ? paletteData.bg : "transparent"
    mask: Region {
        x: dock.x; y: dock.y; width: dock.width; height: dock.visible ? dock.height : 0
        Region { item: backdrop; intersection: Intersection.Combine }
        Region { item: popup; intersection: Intersection.Combine }
    }
    onIsFullscreenChanged: {
        if (menu !== "Overview") dismiss()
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
        function reveal(): void { panel.showChrome() }
        function toggleChrome(): void { panel.toggleChrome() }
        function toggleKeyboardChrome(): void {
            if (panel.peeking || panel.menu !== "") panel.dismiss()
            else {
                panel.keyboardPeek = true
                panel.peeking = true
            }
        }
        function search(): void { panel.toggle("Search") }
        function apps(): void { panel.toggle("Apps") }
        function settings(): void { panel.toggle("Settings") }
        function power(): void { panel.toggle("Power") }
        function toggleDnd(): void { panel.alerts?.toggleDnd() }
        function dnd(): bool { return panel.alerts?.dnd ?? false }
        function history(): void { if (panel.alerts) panel.toggle("History") }
        function audio(): void { panel.toggle("Audio") }
        function utilities(): void { panel.toggle("SystemPanel") }
        function guide(): void { panel.toggle("Guide") }
        function emoji(): void {
            if (panel.settings.emojiFile && panel.has("copyEmoji")) panel.toggle("Emoji")
        }
        function caffeine(): void {
            if (panel.has("caffeineDuration")) panel.toggle("Caffeine")
        }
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
        y: panel.menu === "Search" ? Math.round(parent.height * 0.12) : panel.inputPanel ? parent.height - height - panel.bottomInset : 0
        x: (panel.menu === "Levels" || panel.menu === "Search") ? Math.round((panel.width - width) / 2) : panel.leftPanel ? 0 : panel.width - width
        width: panel.menu ? panel.menuWidth : 0
        height: !panel.menu ? 0 : panel.fitContent ? Math.min(panel.panelHeight, (page.item?.implicitHeight ?? 0) + heading.height + footer.height + 2) : panel.menu === "Search" ? Math.min(panel.panelHeight, ui.searchField + 2 + ui.searchRow * (page.item?.query ? Math.max(1, page.item.matches.length) : 0)) : panel.menu === "Levels" ? 2 * ui.control + 2 : panel.inputPanel ? panel.panelHeight
            : Math.max(0, Math.min(parent.height - ui.dockHeight, panel.leftPanel ? parent.height : panel.panelHeight))
        visible: panel.menu !== ""
        color: panel.paletteData.bg
        clip: true
        border.color: panel.leftPanel ? "transparent" : panel.paletteData.inactive
        PanelHeader {
            id: heading
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
            visible: panel.controlPage && !panel.machineCorner
            height: visible ? ui.control : 0
            title: panel.routes[panel.menu]?.[0] ?? ""
            back: panel.routes[panel.menu]?.[1] ?? ""
        }
        Loader {
            id: page
            anchors { top: heading.bottom; bottom: footer.top; left: parent.left; right: parent.right; leftMargin: 1; rightMargin: 1 }
            clip: true
            source: ["Emoji", "Caffeine"].includes(panel.menu) ? "Choices.qml" : panel.menu ? panel.menu + ".qml" : ""
        }
        Loader {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 1 }
            height: active ? (item?.implicitHeight ?? 0) : 0
            active: panel.menu === "Settings"
            source: "MetricsFooter.qml"
        }
    }
    ChromeLoader {
        id: dock
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        // Keep the warm dock laid out even while hidden. Only its input
        // region and visibility should change when the pill reveals it.
        height: ui.dockHeight
        shown: panel.chromeVisible
        keepWarm: panel.virtualInput
        source: "Dock.qml"
    }
}
