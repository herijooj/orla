import QtQuick

GridView {
    id: tools
    cellWidth: width / 2
    cellHeight: panel.ui.control
    implicitHeight: Math.ceil(count / 2) * cellHeight
    clip: true
    model: [["Screenshot", "screenshot", "full"], ["Capture region", "screenshot", "region"],
        ["Toggle recording", "recording"], ["Emoji / symbols", "characters"], ["Color picker", "pick"],
        ["Read clipboard", "readText"], ["Reload Sway", "reload"],
        ["Mount removable", "mountAll"], ["Unmount removable", "unmountAll"],
        ["Search applications", "search"]]
        .filter(item => ["reload", "search"].includes(item[1]) || panel.has(item[1]))
    delegate: Key {
        required property var modelData
        width: tools.cellWidth
        height: tools.cellHeight
        leftAligned: true
        wrap: true
        label: modelData[0]
        onActivated: {
            if (modelData[1] === "reload") { panel.sway("reload"); panel.menu = "" }
            else if (modelData[1] === "search") panel.menu = "Search"
            else panel.run(modelData[1], modelData.slice(2))
        }
    }
}
