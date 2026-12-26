import QtQuick
import Quickshell

Item {
    id: search
    readonly property string query: field.text.trim().toLowerCase()
    readonly property var matches: {
        if (!query) return []
        const terms = query.split(/\s+/)
        return DesktopEntries.applications.values.filter(app => {
            const text = [app.name, app.genericName, app.id].join(' ').toLowerCase()
            return terms.every(term => text.includes(term))
        }).sort((a, b) => Number(b.name.toLowerCase().startsWith(query))
            - Number(a.name.toLowerCase().startsWith(query)) || a.name.localeCompare(b.name))
    }
    function launch(app) {
        if (!app) return
        if (app.runInTerminal) panel.run('terminalRun', app.command)
        else panel.run('desktop', [app.id])
    }
    TextInput {
        id: field
        x: 16; width: parent.width - 32; height: panel.ui.searchField
        focus: true
        Component.onCompleted: {
            text = panel.searchSeed
            panel.searchSeed = ""
            forceActiveFocus()
            cursorPosition = text.length
        }
        verticalAlignment: TextInput.AlignVCenter
        font.family: panel.settings.mono
        font.pixelSize: panel.ui.type.title
        color: panel.paletteData.fg
        clip: true
        Accessible.name: 'Search applications'
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: 'Search applications…'; visible: !field.text
            font: field.font; color: field.color; opacity: 0.65
        }
        Keys.onDownPressed: results.incrementCurrentIndex()
        Keys.onUpPressed: results.decrementCurrentIndex()
        onAccepted: search.launch(search.matches[Math.max(0, results.currentIndex)])
    }
    ListView {
        id: results
        anchors { top: field.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
        clip: true
        model: search.matches
        onModelChanged: currentIndex = 0
        delegate: Key {
            required property var modelData
            width: results.width; height: panel.ui.searchRow
            leftAligned: true; selected: ListView.isCurrentItem; size: panel.ui.type.action
            label: modelData.name
            onActivated: search.launch(modelData)
        }
        Text {
            x: 16; y: 10; color: panel.paletteData.fg
            visible: search.query && results.count === 0
            font.family: panel.settings.mono
            font.pixelSize: panel.ui.type.body
            text: 'No matching applications'
        }
    }
}
