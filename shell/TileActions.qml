import QtQuick

// Use the real window rectangle, not the midpoint of its enclosing group.
Rectangle {
    id: tile
    required property var win
    required property int unit
    signal moveRequested(double windowId)
    signal editRequested(string command)
    readonly property var box: win?.rect
    readonly property bool vertical: !!box && box.width < 4 * unit && box.height > box.width
    readonly property int side: panel.compact ? 40 : 56
    readonly property int button: box && (vertical ? box.height : box.width) < 4 * unit ? side : unit
    width: vertical ? button : 3 * button
    height: vertical ? 3 * button : button
    x: box ? Math.round(box.x - panel.screen.x + (box.width - width) / 2) : 0
    y: box ? Math.round(box.y - panel.screen.y + (box.height - height) / 2) : 0
    visible: !!box && width <= box.width && height <= box.height
    color: panel.paletteData.bg
    border.width: 1; border.color: panel.paletteData.inactive

    component Action: Key {
        width: tile.button; height: tile.button
        size: panel.compact ? 22 : 30
    }
    Grid {
        columns: tile.vertical ? 1 : 3
        Action {
            id: moveAction
            label: ""
            property color ink: inverted ? panel.paletteData.bg : panel.paletteData.fg
            accessibleLabel: "Move " + (tile.win?.title ?? "window")
            onActivated: tile.moveRequested(tile.win.id)
            onInkChanged: moveIcon.requestPaint()
            Canvas {
                id: moveIcon
                anchors.centerIn: parent
                width: Math.max(16, Math.round(tile.button * 0.42))
                height: width
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.strokeStyle = moveAction.ink
                    ctx.lineWidth = Math.max(2, Math.round(width / 8))
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    ctx.beginPath()
                    ctx.moveTo(width * 0.22, height * 0.78)
                    ctx.lineTo(width * 0.78, height * 0.22)
                    ctx.moveTo(width * 0.36, height * 0.22)
                    ctx.lineTo(width * 0.78, height * 0.22)
                    ctx.lineTo(width * 0.78, height * 0.64)
                    ctx.stroke()
                }
            }
        }
        Action {
            label: "󰊓"; accessibleLabel: "Expand " + (tile.win?.title ?? "window")
            onActivated: tile.editRequested("[con_id=" + tile.win.id + "] fullscreen enable")
        }
        Action {
            label: "×"; accessibleLabel: (panel.compact ? "Close " : "Hold to close ") + (tile.win?.title ?? "window")
            clickOnly: panel.compact
            holdOnly: !panel.compact
            function closeTile() { tile.editRequested("[con_id=" + tile.win.id + "] kill") }
            onActivated: if (panel.compact) closeTile()
            onHeld: if (!panel.compact) closeTile()
        }
    }
}
