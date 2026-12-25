import QtQuick

Item {
    id: guide
    ListView {
        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
        spacing: 12
        bottomMargin: 16
        clip: true
        model: [
            { gap: true, label: "Apps", hint: "Tap to open or close the drawer" },
            { label: "Dock icon", hint: "Tap to open or cycle windows; hold and release for a new window when supported" },
            { label: "Reorder dock", hint: "Drag with a mouse, or hold then drag by touch. Pinned apps remember their order" },
            { label: "Pin / unpin", hint: "Right-click, or hold an icon and drag straight up" },
            { label: "Drawer app", hint: "Hold to pin, or drag onto another app to group" },
            { label: "Reorder apps", hint: "Drop at an edge or tap two apps in Edit" },
            { gap: true, label: "Workspace number", hint: "Tap to switch; hold to move the window there" },
            { dynamic: true, label: "+", hint: "New workspace at the end. Shown only on a workspace with windows; hold to move the window there" },
            { label: "Magnifier", hint: "Tap to open or close the overview" },
            { label: "Overview", hint: "Tap a workspace to switch or a window to focus; drag a preview to another workspace to move it without following. While dragging, drop on + for a new workspace" },
            { gap: true, label: "List", hint: "Tap on a workspace to see its windows, including hidden ones" },
            { label: "Window row", hint: "Tap to focus; tap Close, then Confirm to close" },
            { label: "Cancel close", hint: "Tap Cancel instead of Confirm" },
            { virtual: true, gap: true, label: "Keyboard", hint: "Tap to show or hide; hold to toggle automatic opening" },
            { virtual: true, label: "Touchpad", hint: "Tap for the pointer or hold for editing keys. Slide on the pad to move; tap to click" },
            { virtual: true, label: "Drag / Release", hint: "Tap Drag, move the pointer, then tap Release to drop" },
            { virtual: true, label: "Letter", hint: "Hold for accents on supported layouts" },
            { gap: true, label: "×", hint: "Hold to close the focused window" },
            { gap: true, label: "Expand", hint: "Tap to expand the focused window or restore the layout" },
            { label: "Arrange", hint: "Tap the tiled button beside Expand. Select a window, then tap Focus to return to it" },
            { label: "Resize", hint: "Drag a divider. Release to apply the new split" },
            { label: "Move a tile", hint: "Drop on a window to swap, on an arrow to move one step, or on a number to send to that workspace" },
            { label: "Window controls", hint: "Use the focused window controls for floating, tabbed or fullscreen layouts" },
            { gap: true, label: "Brightness / volume", hint: "Tap for sliders; slide or scroll to adjust. Hold volume to mute; hold brightness for auto mode when supported" },
            { label: "Wi-Fi / Bluetooth", hint: "Tap for devices; hold Wi-Fi for settings or Bluetooth to toggle" },
            { label: "Theme", hint: "Tap for light/dark; hold for night light when available. Crescent means it’s on" },
            { label: "Clock / battery", hint: "Tap for system tools and power settings" },
            { label: "Volume percentage", hint: "Tap to choose audio output" },
            { label: "Power profile", hint: "Tap to change performance mode when supported" },
            { gap: true, label: "Reveal controls", hint: "Touch the top-left corner" },
            { label: "Hide controls", hint: "Tap outside or wait; controls stay visible on empty desktops" },
            { label: "Log out", hint: "Clock → power → Log out" }
        ].filter(item => (!item.virtual || panel.virtualInput) && (!item.dynamic || panel.settings.dynamicWorkspaces))
        delegate: Row {
            required property var modelData
            width: ListView.view.width
            spacing: 12
            topPadding: modelData.gap ? 12 : 0
            Text {
                width: (parent.width - parent.spacing) * 0.38
                text: modelData.label
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.family: panel.settings.mono
                font.pixelSize: panel.ui.type.body - 1
                color: panel.paletteData.fg
            }
            Text {
                width: (parent.width - parent.spacing) * 0.62
                text: modelData.hint
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.family: panel.settings.mono
                font.pixelSize: panel.ui.type.body - 1
                color: panel.paletteData.fg
            }
        }
    }
}
