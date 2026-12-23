import QtQuick

GridView {
    id: tools
    cellWidth: width / 2
    cellHeight: height / 5
    clip: true
    model: [["Screenshot", "screenshot", "full"], ["Capture region", "screenshot", "region"],
        ["Toggle recording", "recording"], ["Emoji / symbols", "characters"], ["Color picker", "pick"],
        ["Read clipboard", "readText"], ["Reload Sway", "reload"]]
        .filter(item => item[1] === "reload" || panel.has(item[1]))
    delegate: Key {
        required property var modelData
        width: tools.cellWidth
        height: tools.cellHeight
        leftAligned: true
        label: modelData[0]
        onActivated: {
            if (modelData[1] === "reload") { panel.sway("reload"); panel.menu = "" }
            else panel.run(modelData[1], modelData.slice(2))
        }
    }
}
