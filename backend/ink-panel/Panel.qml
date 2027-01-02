// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import Orla.Ink 1.0

Rectangle {
    id: panel
    width: 850
    height: keyboardHeight
    readonly property var settings: Object.assign({}, baseStyle, hostStyle, userStyle)
    readonly property string mode: lightTheme ? "light" : "dark"
    readonly property var paletteData: Object.assign({}, baseStyle.colors[mode],
        hostStyle.colors?.[mode] || {}, userStyle.colors?.[mode] || {})
    readonly property var ui: ({control: height < 240 ? 48 : 56, gap: 12, type: {action: 16, title: 18}})
    FontLoader { source: panel.settings.fontFile ? "file://" + panel.settings.fontFile : "" }
    color: paletteData.bg
    property string localeCode: "pt-BR"
    property string preview: ""
    property int scaleHeight: 50
    property bool sizing: false
    property bool readyToInsert: false
    property bool automatic: allowFlow
    property bool drafting: false
    readonly property bool flowing: automatic && !sizing

    function cancelDraft() {
        if (drafting) worker.send("cancel")
        drafting = false
    }
    function finish() {
        if (!drafting || !readyToInsert || !flowing || !worker.send("finish")) return false
        drafting = false
        ink.clear()
        return true
    }
    function edit(action) {
        if (ink.hasInk && automatic) {
            if (action === "backspace") { ink.undo(); return }
            if (!finish()) return
        }
        worker.send(action)
    }
    function invalidate() {
        timer.stop()
        commitTimer.stop()
        readyToInsert = false
        worker.cancel()
        preview = ""
    }
    function refresh() {
        invalidate()
        if (!ink.hasInk || !flowing) cancelDraft()
        if (ink.hasInk) timer.restart()
    }
    Timer {
        id: timer
        interval: panel.flowing ? 200 : 400
        onTriggered: worker.recognize(ink, panel.localeCode, panel.scaleHeight)
    }
    Timer {
        id: commitTimer
        // Recognition starts 200 ms after pen-up. Leave another second
        // for a delayed accent or correction, even on a slow recognizer.
        interval: 1000
        onTriggered: if (!backspace.inverted) panel.finish()
    }
    Connections {
        target: worker
        function onResult(text, canInsert) {
            panel.preview = text || qsTr("No match — try another size")
            panel.readyToInsert = canInsert
            if (panel.flowing && canInsert) {
                panel.drafting = worker.send("draft")
                if (panel.drafting) commitTimer.restart()
            } else panel.cancelDraft()
        }
    }
    component Action: Key {
        clickOnly: true
        muted: !enabled
        Layout.minimumWidth: 48
        Layout.preferredWidth: Math.max(64, label.length * 10 + 24)
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: panel.ui.gap
        anchors.rightMargin: panel.ui.gap
        spacing: 0
        RowLayout {
            spacing: 4
            Repeater {
                model: ["pt-BR", "en-US"]
                Action {
                    required property string modelData
                    label: modelData.toUpperCase()
                    selected: panel.localeCode === modelData
                    onActivated: { panel.localeCode = modelData; panel.refresh() }
                }
            }
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.leftMargin: panel.ui.gap
                Layout.rightMargin: panel.ui.gap
                elide: Text.ElideRight
                color: panel.paletteData.fg
                font.family: panel.settings.mono
                font.pixelSize: panel.ui.type.title
                textFormat: Text.PlainText
                text: panel.preview || (ink.hasInk ? "…" : "")
            }
            Action {
                visible: allowFlow
                label: panel.automatic ? qsTr("Auto") : qsTr("Manual")
                accessibleLabel: qsTr("Automatic insertion")
                selected: panel.automatic
                onActivated: { panel.automatic = !panel.automatic; panel.refresh() }
            }
            Action {
                visible: attachedToStevia && !panel.automatic
                label: qsTr("Insert")
                enabled: panel.readyToInsert && ink.hasInk
                selected: enabled
                onActivated: if (worker.send("insert")) ink.clear()
            }
            Action {
                label: attachedToStevia ? qsTr("Keyboard") : qsTr("Close")
                onActivated: { panel.cancelDraft(); panel.Window.window.close() }
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            Repeater {
                model: [0.32, 0.72]
                Rectangle {
                    required property real modelData
                    width: parent.width
                    y: Math.round(parent.height * modelData)
                    height: 1
                    color: panel.paletteData.inactive
                    opacity: modelData > 0.5 ? 1 : 0.5
                }
            }
            InkCanvas {
                id: ink
                anchors.fill: parent
                inkColor: panel.paletteData.fg
                mouseEnabled: allowMouse
                onWrapRequested: panel.finish()
                onDrawingStarted: panel.invalidate()
                onInkChanged: panel.refresh()
            }
        }
        RowLayout {
            spacing: 4
            Action { label: qsTr("Undo"); enabled: ink.hasInk; onActivated: ink.undo() }
            Action { label: qsTr("Clear"); enabled: ink.hasInk; onActivated: ink.clear() }
            Action {
                label: panel.sizing ? qsTr("Size %1").arg(panel.scaleHeight) : qsTr("Size")
                selected: panel.sizing
                onActivated: { panel.sizing = !panel.sizing; panel.refresh() }
            }
            Repeater {
                model: [-5, 5]
                Action {
                    required property int modelData
                    visible: panel.sizing
                    label: modelData < 0 ? "−" : "+"
                    accessibleLabel: modelData < 0 ? qsTr("Decrease recognition size") : qsTr("Increase recognition size")
                    enabled: panel.scaleHeight + modelData >= 20 && panel.scaleHeight + modelData <= 100
                    onActivated: { panel.scaleHeight += modelData; panel.refresh() }
                }
            }
            Item { Layout.fillWidth: true }
            Action { visible: attachedToStevia; label: qsTr("Space"); onActivated: panel.edit("space") }
            Action {
                id: backspace
                visible: attachedToStevia
                label: qsTr("Backspace")
                accessibleLabel: qsTr("Backspace, hold to delete a word")
                clickOnly: false
                holdOnly: true
                // This unselected Key inverts only for the duration of a press.
                onInvertedChanged: {
                    if (inverted) commitTimer.stop()
                    else if (panel.drafting && panel.readyToInsert) commitTimer.restart()
                }
                onActivated: panel.edit("backspace")
                onHeld: {
                    if (panel.automatic && ink.hasInk) {
                        if (panel.readyToInsert && panel.drafting && worker.send("word")) {
                            panel.drafting = false
                            ink.clear()
                        }
                    } else worker.send("word")
                }
            }
            Action { visible: attachedToStevia; label: qsTr("Enter"); onActivated: panel.edit("enter") }
        }
    }
}
