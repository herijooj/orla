import QtQuick

Item {
    id: guide
    ListView {
        anchors.fill: parent
        clip: true
        model: [
            ["Hold an app", "Pin it to the dock or drag onto another app to group"],
            ["Hold a dock icon", "Release for a new window, if the app supports it"],
            ["Pin or unpin", "Hold a dock icon, drag straight up until Pin or Unpin appears, then release"],
            ["Tap a dock icon", "Open an app or cycle through its windows"],
            ["Move an app", "Drop at a tile edge to reorder, or tap two tiles in Edit"],
            ["Tap / hold a number", "Switch workspace / move the window there"],
            ["Tap / hold keyboard", "Show or hide keyboard / toggle automatic opening"],
            ["Hold touchpad", "Show editing keys"],
            ["Hold a letter", "Choose an accent on supported keyboard layouts"],
            ["Hold ×", "Close the focused window"],
            ["Brightness / volume", "Slide sideways or scroll to adjust. Tap for sliders."],
            ["Hold volume", "Mute or unmute"],
            ["Hold brightness", "Toggle automatic brightness on supported devices"],
            ["Wi-Fi / Bluetooth", "Tap for devices. Hold Wi-Fi for settings or Bluetooth to toggle."],
            ["Theme", "Tap to switch light and dark. Hold for night light when combined; a crescent means it’s on."],
            ["Tap clock / battery", "Open system tools and power settings"],
            ["Tap volume percentage", "Choose audio output"],
            ["Tap power profile", "Leaf: saver · gauge: balanced · rocket: performance if supported"],
            ["Reorder dock", "Hold a pinned icon and drag it onto another pinned icon"],
            ["Reveal controls", "Touch the top-left corner"],
            ["Hide controls", "Tap outside or wait for auto-hide. Empty desktops keep controls visible."],
            ["Tap / hold expand", "Expand or restore the focused window / arrange windows"],
            ["Clock → ⏻ → Log out", "End the Sway session"]
        ]
        delegate: Row {
            required property var modelData
            Key { width: guide.width * 0.4; label: modelData[0]; size: 14; leftAligned: true; wrap: true; muted: true }
            Key { width: guide.width * 0.6; label: modelData[1]; size: 14; leftAligned: true; wrap: true }
        }
    }
}
