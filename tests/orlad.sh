#!/usr/bin/env bash
# Exercise the actual Blood binary and DeviceState together, without a compositor.
# Put the Orla launcher on PATH and pass the path of the packaged orlad.
set -euo pipefail
orlad=$(realpath "${1:?usage: tests/orlad.sh /path/to/orlad}")
test -x "$orlad"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$(dirname "$0")/../shell/DeviceState.qml" "$work/"
cd "$work"
mkdir light
printf '200\n' >light/max_brightness
printf '100\n' >light/brightness
cat >shell.qml <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
ShellRoot {
    id: panel
    property bool barVisible: false
    property var settings: ({commands: {
        statusStream: [Quickshell.env("ORLAD"), "watch"],
        status: ["bash", "-c", "touch unexpected-poll; echo 5%"]
    }})
    function has(key) { return !!settings.commands[key]?.length }
    property DeviceState device: DeviceState {}
    property int phase: 0
    property double seq: 0
    property double start: 0
    Process { id: fixture }
    Timer {
        running: true; repeat: true; interval: 50
        onTriggered: {
            const d = panel.device
            if (panel.phase === 0) {
                if (d.streaming) return Qt.quit()
                panel.barVisible = true
                panel.phase++
            } else if (panel.phase === 1 && d.streaming && !d.stale && d.brightness === 50) {
                panel.seq = d.sequence
                fixture.exec(["bash", "-c", "touch tablet-rotation-locked"])
                panel.phase++
            } else if (panel.phase === 2 && d.sequence > panel.seq && d.flags.includes("rotation")) {
                panel.barVisible = false
                panel.start = Date.now()
                panel.seq = d.sequence
                panel.phase++
            } else if (panel.phase === 3 && Date.now() - panel.start > 250) {
                fixture.exec(["bash", "-c", "rm tablet-rotation-locked; echo 150 >light/brightness; touch tablet-auto-brightness"])
                panel.phase++
            } else if (panel.phase === 4 && !fixture.running && Date.now() - panel.start > 600) {
                if (d.sequence !== panel.seq) return Qt.quit()
                panel.barVisible = true
                panel.phase++
            } else if (panel.phase === 5 && d.sequence > panel.seq && d.brightness === 75 && d.automatic && !d.flags.includes("rotation")) {
                panel.seq = d.sequence
                d.update()
                panel.phase++
            } else if (panel.phase === 6 && d.sequence > panel.seq && !d.stale) {
                console.log("ORLAD-PASS")
                Qt.quit()
            }
        }
    }
}
QML
if ! env -i PATH="$PATH" HOME="$work" XDG_RUNTIME_DIR="$work" ORLAD="$orlad" ORLAD_BACKLIGHT="$work/light" \
    ORLA_SHELL_DIR="$work" QT_QPA_PLATFORM=offscreen timeout 7 dbus-run-session -- bash -c \
    'export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"; exec orla' >log 2>&1 \
    || ! grep -q ORLAD-PASS log || [[ -e unexpected-poll ]]; then
  cat log >&2
  exit 1
fi
echo 'orlad: real stream, file events, pause, resume and forced refresh passed'
