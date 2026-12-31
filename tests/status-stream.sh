#!/usr/bin/env bash
# Synthetic DeviceState integration test; no compositor or host services needed.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$(dirname "$0")/../shell/DeviceState.qml" "$work/"
cd "$work"
cat > producer <<'SH'
set -eu
n=$(wc -l < starts)
echo start >> starts
snapshot() {
  printf '{"version":1,"sequence":%s,"brightness":%s,"flags":["test"],"unavailable":["sensor"]}\n' "$1" "$2"
}
while read -r line; do
  echo "$line" >> requests
  case $n:$line in
    0:visible) snapshot 2 42; snapshot 1 12 ;;
    0:refresh) snapshot 4 71 ;;
    1:visible) echo invalid ;;
    2:visible) : ;; # startup timeout
    3:visible|4:visible) snapshot 1 -1 ;; # ignore refresh and replay old sequence on reveal
    5:visible) echo '{"version":1,"sequence":1,"brightness":-1,"flags":["test"],"unavailable":["brightness"]}' ;;
    5:refresh) echo '{"version":1,"sequence":2,"brightness":-1,"flags":[],"unavailable":["brightness","flags","provider"]}' ;;
  esac
  if [[ $n:$line == 0:visible && -f reconnect ]]; then exit 1; fi
  if [[ $line == hidden ]]; then touch reconnect; fi
done
SH
: > starts
cat > shell.qml <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    id: panel
    property bool barVisible: false
    property var settings: ({commands: {
        statusStream: ["bash", "producer"], status: ["bash", "-c", "echo poll >> polls; echo 55%"],
        backlight: ["bash", "-c", "echo $0 >> writes"]
    }})
    function has(key) { return !!settings.commands[key]?.length }
    property DeviceState device: DeviceState {}
    property int tick: 0
    Timer {
        running: true; repeat: true; interval: 250
        onTriggered: {
            ++panel.tick
            const d = panel.device
            console.log("step", panel.tick, d.brightness, d.streaming, d.sequence)
            switch (panel.tick) {
            case 1: if (d.streaming) return Qt.quit(); panel.barVisible = true; break
            case 4:
                if (d.brightness !== 42 || !d.flags.includes("test") || !d.unavailable.includes("sensor")) return Qt.quit()
                d.adjust(false, 71); d.snapshot('{"version":1,"sequence":3,"brightness":10,"flags":[],"unavailable":[]}')
                if (d.brightness !== 71) return Qt.quit()
                break
            case 8:
                if (d.sequence !== 4 || d.brightness !== 71) return Qt.quit()
                panel.barVisible = false; break
            case 10: panel.barVisible = true; break
            case 13:
                if (d.streaming || d.brightness !== 55) return Qt.quit()
                break // let the first retry start automatically
            case 34: case 66:
                if (d.streaming || d.brightness !== 55) return Qt.quit()
                panel.barVisible = false; break
            case 50: case 68: panel.barVisible = true; break
            case 72:
                if (d.brightness !== -1 || d.stale || d.sequence !== 1) return Qt.quit()
                d.update(); break
            case 87:
                if (d.streaming || d.brightness !== 55) return Qt.quit()
                panel.barVisible = false; break
            case 88: panel.barVisible = true; break
            case 91:
                if (d.sequence !== 1 || d.stale) return Qt.quit()
                panel.barVisible = false; break
            case 92: panel.barVisible = true; break
            case 107:
                if (d.streaming || d.brightness !== 55) return Qt.quit()
                panel.barVisible = false; break
            case 108: panel.barVisible = true; break
            case 111:
                if (d.brightness !== -1 || !d.flags.includes("test") || !d.unavailable.includes("brightness")) return Qt.quit()
                d.update(); break
            case 114:
                if (!d.streaming && d.brightness === 55) console.log("STREAM-PASS")
                Qt.quit()
            }
        }
    }
}
QML
run() {
  env -i PATH="$PATH" HOME="$work" XDG_RUNTIME_DIR="$work" ORLA_SHELL_DIR="$work" QT_QPA_PLATFORM=offscreen \
    timeout 35 dbus-run-session -- bash -c 'export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"; exec orla'
}
if ! run >log 2>&1 || ! grep -q STREAM-PASS log; then cat log >&2; exit 1; fi
[[ $(wc -l < starts) == 6 && $(wc -l < polls) == 6 && $(<writes) == 71% ]]
[[ $(<requests) == $'visible\nrefresh\nhidden\nvisible\nvisible\nvisible\nvisible\nrefresh\nvisible\nhidden\nvisible\nvisible\nrefresh' ]]
echo 'status stream passed'
