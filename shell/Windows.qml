import QtQuick

Column {
    id: windows
    property string mode: "focus"
    readonly property int cell: Math.floor(height / 5)
    component Choice: Key {
        width: windows.width / 4
        height: windows.cell
    }
    Row {
        Repeater {
            model: ["Focus", "Move", "Resize"]
            delegate: Choice {
                required property string modelData
                label: ({ Focus: "󰋱", Move: "󰁁", Resize: "󰩨" })[modelData] + "  " + modelData
                selected: windows.mode === modelData.toLowerCase()
                onActivated: windows.mode = modelData.toLowerCase()
            }
        }
        Choice { label: "󰄬  Done"; onActivated: panel.menu = "" }
    }
    Row {
        Repeater {
            model: ["left", "up", "down", "right"]
            delegate: Choice {
                required property string modelData
                required property int index
                readonly property bool resizing: windows.mode === "resize"
                label: resizing ? ["Narrower", "Taller", "Shorter", "Wider"][index] : ["←", "↑", "↓", "→"][index]
                size: resizing ? 16 : 24
                onActivated: {
                    const resize = ["shrink width", "grow height", "shrink height", "grow width"]
                    panel.sway(resizing ? "resize " + resize[index] + " 5 ppt or 40 px" : windows.mode + " " + modelData)
                }
            }
        }
    }
    Grid {
        columns: 4
        Repeater {
            model: [["󰤻  Split ↔", "split h"], ["󰤼  Split ↕", "split v"], ["󰓩  Tabbed", "layout tabbed"], ["󰆧  Stacked", "layout stacking"],
                    ["󰕰  Tiled", "layout toggle split"], ["󰖲  Floating", "floating toggle"], ["󰊓  Fullscreen", "fullscreen toggle"], ["Focus next  →", "focus next"]]
            delegate: Choice {
                required property var modelData
                label: modelData[0]
                onActivated: panel.sway(modelData[1])
            }
        }
    }
    Row {
        Choice { label: "Move to prev"; onActivated: panel.run("workspace", ["move", "prev"], true) }
        Choice { label: "Move to next"; onActivated: panel.run("workspace", ["move", "next"], true) }
        Choice { label: "Focus prev"; onActivated: panel.sway("focus prev") }
        Choice { label: "×  Close window"; onActivated: panel.run("close") }
    }
}
