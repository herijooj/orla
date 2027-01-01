import QtQuick
import Quickshell

// Live cards and history use the same text rules. History never holds a
// Notification object, since its lifetime ends on dismissal.
Item {
    id: row
    required property var notice
    property bool preview: false
    property string level: ""
    readonly property string title: notice.summary.trim() || notice.appName.trim()
    readonly property string detail: {
        const text = notice.body.trim()
        if (text === title) return ""
        return title && text.startsWith(title + ": ") ? text.slice(title.length + 2).trim() : text
    }
    readonly property string icon: notice.appIcon || ""
    readonly property int size: panel.ui.type.symbol
    readonly property int gap: panel.ui.gap
    readonly property int percent: parseInt(notice.body) || 0
    implicitHeight: Math.max(size, level ? value.implicitHeight : copy.implicitHeight)
    Image {
        id: image
        anchors.verticalCenter: parent.verticalCenter
        width: row.size; height: width
        sourceSize.width: width; sourceSize.height: height
        fillMode: Image.PreserveAspectFit
        source: row.level || !row.icon ? "" : row.icon.startsWith("/") ? "file://" + row.icon
            : row.icon.startsWith("file://") ? row.icon : Quickshell.iconPath(row.icon, true)
    }
    Text {
        anchors.centerIn: image
        visible: image.status !== Image.Ready
        text: row.level === "brightness" ? "󰃠" : row.level === "volume" ? (row.percent ? "󰕾" : "󰝟") : "󰂚"
        font.family: panel.settings.mono; font.pixelSize: row.size
        color: panel.paletteData.fg
    }
    Column {
        id: copy
        visible: !row.level
        x: row.size + row.gap; width: parent.width - x; spacing: 2
        Text {
            width: parent.width; visible: !!text
            text: row.title; textFormat: Text.PlainText; wrapMode: Text.Wrap
            maximumLineCount: row.preview ? 2 : 2147483647; elide: Text.ElideRight
            font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
            color: panel.paletteData.fg
        }
        Text {
            width: parent.width; visible: !!text
            text: row.detail; textFormat: Text.PlainText; wrapMode: Text.Wrap
            maximumLineCount: row.preview ? 2 : 2147483647; elide: Text.ElideRight
            font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body - 1
            color: panel.paletteData.fg
        }
    }
    Rectangle {
        visible: !!row.level
        anchors { left: image.right; right: value.left; verticalCenter: parent.verticalCenter; margins: row.gap }
        height: 5; color: panel.paletteData.inactive
        Rectangle {
            height: parent.height; width: parent.width * Math.max(0, Math.min(100, row.percent)) / 100
            color: panel.paletteData.fg
        }
    }
    Text {
        id: value
        visible: !!row.level
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: !row.level ? "" : /^\d+%?$/.test(row.detail) ? row.percent + "%" : row.detail
        width: Math.min(implicitWidth, row.width / 2); elide: Text.ElideRight; textFormat: Text.PlainText
        font.family: panel.settings.mono; font.pixelSize: panel.ui.type.body
        color: panel.paletteData.fg
    }
}
