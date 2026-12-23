import QtQuick

Item {
    id: keys
    property string mode: "Edit"
    readonly property var layouts: ({
        Edit: ["Copy", "Paste", "Cut", "Undo", "Redo", "Select all", "Find", "Save", "Esc", "Tab", "Home", "End", "←", "↑", "↓", "→"],
        Terminal: ["Copy", "Paste", "Ctrl+C", "Ctrl+D", "Ctrl+L", "Ctrl+R", "Esc", "Tab", "|", "~", "`", "\\", "{", "}", "[", "]", "←", "↑", "↓", "→"],
        Português: Array.from("çáàâãéêíóôõúÇÁÀÂÃÉÊÍÓÔÕÚ")
    })
    function send(key) {
        const shortcut = { Copy: "c", Paste: "v", Cut: "x", Undo: "z", Redo: "z", "Select all": "a", Find: "f", Save: "s" }
        const special = { Esc: "Escape", Tab: "Tab", Home: "Home", End: "End", "←": "Left", "↑": "Up", "↓": "Down", "→": "Right" }
        const shift = key === "Redo" || (mode === "Terminal" && (key === "Copy" || key === "Paste"))
        let args = []
        if (shortcut[key] || key.startsWith("Ctrl+")) {
            args = ["-M", "ctrl"]
            if (shift) args.push("-M", "shift")
            args.push("-k", shortcut[key] ?? key.slice(-1).toLowerCase())
            if (shift) args.push("-m", "shift")
            args.push("-m", "ctrl")
        } else args = special[key] ? ["-k", special[key]] : [key]
        panel.run("type", args, true)
    }
    Row {
        id: tabs
        Repeater {
            model: ["Edit", "Terminal", "Português", "Done"]
            delegate: Key {
                required property string modelData
                label: modelData
                selected: keys.mode === label
                width: keys.width / 4
                onActivated: {
                    if (label === "Done") panel.menu = ""
                    else keys.mode = label
                }
            }
        }
    }
    Grid {
        anchors.top: tabs.bottom
        columns: keys.mode === "Português" ? 6 : keys.mode === "Terminal" ? 5 : 4
        id: pad
        Repeater {
            model: keys.layouts[keys.mode]
            delegate: Key {
                required property string modelData
                label: modelData
                width: keys.width / pad.columns
                height: (keys.height - tabs.height) / 4
                onActivated: keys.send(label)
            }
        }
    }
}
