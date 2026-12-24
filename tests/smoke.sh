#!/usr/bin/env bash
# Never send input to an existing compositor or use the user's saved layout.
set -euo pipefail
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET SWAYSOCK I3SOCK ORLA_CONFIG ORLA_PROFILE ORLA_SHELL_DIR TABLET_THEME DBUS_SESSION_BUS_ADDRESS DBUS_SYSTEM_BUS_ADDRESS PIPEWIRE_REMOTE PIPEWIRE_RUNTIME_DIR XAUTHORITY
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" XDG_RUNTIME_DIR="$work/run" XDG_STATE_HOME="$work/state" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data"
mkdir -m700 "$XDG_RUNTIME_DIR"
export WLR_BACKENDS=headless WLR_RENDERER=pixman QT_QUICK_BACKEND=software GIO_USE_VFS=local
printf 'output * mode 1536x1024\nxwayland disable\nseat seat0 fallback true\n' > "$work/sway.conf"
mkdir -p "$XDG_DATA_HOME/applications" "$XDG_STATE_HOME"
for app in Alpha Beta; do
  printf '[Desktop Entry]\nType=Application\nName=Orla %s\nExec=true\n' "$app" > "$XDG_DATA_HOME/applications/orla-$app.desktop"
done
orla init
if orla init 2>/dev/null; then echo 'init overwrote user files' >&2; exit 1; fi
# Use fixture status instead of reading the host backlight.
printf '{"revealMs":1750,"colors":{"dark":{"bg":"#101010"}},"commands":{"status":["echo","50%%"]}}\n' > "$XDG_CONFIG_HOME/orla/settings.json"
# Include new components even before Git-based flakes pick them up.
cp -R "$(dirname "$0")/../shell/." "$XDG_CONFIG_HOME/orla/shell/"
cd "$XDG_CONFIG_HOME/orla/shell"
# Test-only route selection and probes on the disposable user copy. Tab and
# drawer clicks still go through the headless compositor.
awk '/id: connections$/ {print; print "    readonly property var smokeTabItem: content.item"; print "    readonly property var smokeTabs: tabs"; next}1' ConnectionsPanel.qml > test.qml
mv test.qml ConnectionsPanel.qml
awk '/accessibleLabel: "Applications"$/ {print; print "        objectName: \"smokeDrawerButton\""; next}1' Dock.qml > test.qml
mv test.qml Dock.qml
awk '/id: drawer$/ {print; print "    property alias smokeField: field.text"; next}1' Apps.qml > test.qml
mv test.qml Apps.qml
cat > probe.qml.inc <<'QML'
        function open(name: string): void { panel.toggle(name) }
        function folderTest(): string {
            const d = page.item
            d.smokeField = "Orla Alpha"
            if (d.entries.length !== 1) return "search failed"
            const ids = d.apps.filter(a => ["Orla Alpha", "Orla Beta"].includes(a.name)).map(a => a.id)
            panel.saveArrangement([{ name: "Folder", ids }])
            return "ok"
        }
        function renameTest(): string {
            const d = page.item
            d.navigate(0, true)
            d.smokeField = "Renamed"
            if (d.query || d.entries.length !== 2) return "rename filtered folder"
            if (d.folder !== 0 || d.smokeField !== "Renamed") return "editor not ready"
            d.rename()
            return "ok"
        }
        function reopenTest(): string {
            const d = page.item
            d.navigate(0, false)
            if (d.query) return "folder name became a search query"
            if (d.entries.length !== 2) return "missing folder entries"
            if (d.slotsList[0].name !== "Renamed") return "folder rename did not persist"
            d.navigate(-1, false)
            return "ok"
        }
        function point(item, x, y) {
            const p = item.mapToItem(panel.contentItem, x, y)
            return [Math.round(p.x), Math.round(p.y + (panel.fitWorkspace ? panel.topHeight : 0))]
        }
        function probe(): string {
            const o = panel.menu === "Overview" ? page.item : null
            const cells = []
            if (o) for (let i = 0; i < 6; ++i) {
                const p = o.mapToItem(panel.contentItem, o.cellX(i), o.cellY(i))
                cells.push({ x: Math.round(p.x + o.cellWidth / 2), y: Math.round(panel.topHeight + p.y + o.cellHeight / 2),
                    right: Math.round(p.x + o.cellWidth), top: Math.round(panel.topHeight + p.y) })
            }
            const connection = panel.menu === "ConnectionsPanel" ? page.item : null
            const tabs = connection?.smokeTabs
            const drawer = dock.children.find(item => item.objectName === "smokeDrawerButton")
            return JSON.stringify({ width: panel.width, menu: panel.menu, top: panel.topHeight,
                peeking: panel.peeking, loaded: page.status === Loader.Ready && !!page.item,
                metrics: footer.active || !!footer.item || footer.height > 0,
                metricsLoaded: footer.status === Loader.Ready && !!footer.item,
                connection: connection?.smokeTabItem ? (connection.bluetooth ? "Bluetooth" : "Wi-Fi") : null,
                tabs: tabs ? [0.25, 0.75].map(f => point(tabs, tabs.width * f, tabs.height / 2)) : [],
                drawer: dock.visible && drawer ? point(drawer, drawer.width / 2, drawer.height / 2) : null,
                reveal: panel.settings.revealMs, bg: panel.settings.colors.dark.bg,
                centered: dock.x * 2 + dock.width === panel.width, tree: panel.settings.commands.tree.length,
                ws: panel.workspaceTree.workspaces, cells, drop: o?.drop, closeId: o?.closeId, pressed: o?.pressedId, pointer: o?.pointer })
        }
QML
awk '/target: "tablet"/ {print; while ((getline line < "probe.qml.inc") > 0) print line; next}1' shell.qml > test.qml
mv test.qml shell.qml
# No service activation on this bus (including desktop portals).
cat > "$work/dbus.conf" <<'DBUS'
<busconfig>
  <type>session</type>
  <listen>unix:tmpdir=/tmp</listen>
  <policy context="default">
    <allow send_destination="*"/>
    <allow receive_sender="*"/>
    <allow own="*"/>
  </policy>
</busconfig>
DBUS
if ! timeout 60 dbus-run-session --config-file="$work/dbus.conf" -- bash -eu -o pipefail <<'TEST'
# Wi-Fi enables scanning on load; route all device D-Bus clients to the test bus.
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
sway -c "$HOME/sway.conf" > "$HOME/sway.log" 2>&1 & sw=$!
trap 'kill ${shell:-} "$sw" 2>/dev/null || true' EXIT
export SWAYSOCK="$XDG_RUNTIME_DIR/sway-ipc.$UID.$sw.sock"
for i in {1..60}; do [[ -S $SWAYSOCK ]] && break; sleep .1; done
[[ -S $SWAYSOCK ]]
for socket in "$XDG_RUNTIME_DIR"/wayland-*; do if [[ -S $socket ]]; then export WAYLAND_DISPLAY=${socket##*/}; break; fi; done
: "${WAYLAND_DISPLAY:?no isolated display}"
# A headless seat needs a pointer capability before Qt will receive clicks.
pointer=$(orla profile | jq -er '.commands.pointer[0]')
coproc PAD { "$pointer"; }
printf 'move 1 1\n' >&"${PAD[1]}"
orla > "$HOME/orla.log" 2>&1 & shell=$!
ipc(){ orla ipc call tablet "$@"; }
expect(){
  for i in {1..45}; do
    state=$(ipc probe 2>/dev/null || true)
    if [[ -n $state ]] && jq -e "$1" <<<"$state" >/dev/null 2>&1; then return; fi
    sleep .1
  done
  echo "Expected $1; got $state" >&2; exit 1
}
cursor(){ swaymsg -s "$SWAYSOCK" "seat seat0 cursor $*" >/dev/null; }
center(){ cursor set "$(jq -r ".cells[$1].x" <<<"$state")" "$(jq -r ".cells[$1].y" <<<"$state")"; }
tap(){ cursor press button1; cursor release button1; }
tap_at(){
  local x y
  read -r x y < <(jq -er "$1 | @tsv" <<<"$state")
  cursor set "$x" "$y"; tap
}
expect_page(){
  local metrics='.metrics|not'
  if [[ $1 == Settings ]]; then metrics='.metrics and .metricsLoaded'; fi
  expect ".width==$width and .menu==\"$1\" and .loaded and .centered and .top==48 and ($metrics)"
}
overview(){ ipc overview; sleep .3; expect '.menu=="Overview" and (.cells|length)==6'; }
expect '.reveal==1750 and .bg=="#101010" and .tree>0 and (.ws|length)==5'
alacritty --title survivor -e sleep 65 > "$HOME/survivor.log" 2>&1 &
expect '.ws[0].windows[0].title=="survivor"'
for width in 1536 1024; do
  if [[ $width == 1024 ]]; then swaymsg -s "$SWAYSOCK" 'output HEADLESS-1 transform 90' >/dev/null; fi
  for page in Overview Settings Levels ConnectionsPanel Audio Guide Tools Power Touchpad Windows Keys; do
    ipc open "$page"
    expect_page "$page"
    if [[ $page == ConnectionsPanel ]]; then
      expect '.connection=="Wi-Fi"'
      tap_at '.tabs[1]'; expect '.connection=="Bluetooth" and (.metrics|not)'
      tap_at '.tabs[0]'; expect '.connection=="Wi-Fi" and (.metrics|not)'
    fi
    ipc dismiss
  done
  # The Super binding calls the same timed reveal as the corner, not Apps.
  ipc reveal
  expect '.peeking and .menu=="" and .drawer!=null'
  expect '(.peeking|not) and .menu=="" and .drawer==null'
  # Reveal chrome, then open and close the drawer with the dock button.
  cursor set 24 8; tap; expect '.menu=="" and .drawer!=null'
  tap_at '.drawer'; expect_page Apps
  for action in folderTest renameTest reopenTest; do
    result=$(ipc "$action"); [[ $result == ok ]] || { echo "Drawer: $result" >&2; exit 1; }
    # Let FileView finish each asynchronous write before the next edit.
    [[ $action == reopenTest ]] && break
    name=Folder; if [[ $action == renameTest ]]; then name=Renamed; fi
    for i in {1..30}; do
      if jq -e --arg name "$name" '(.arrangement | fromjson)[0].name==$name' "$XDG_STATE_HOME/tablet-favorites.json" >/dev/null 2>&1; then break; fi
      sleep .1
    done
    jq -e --arg name "$name" '(.arrangement | fromjson)[0].name==$name' "$XDG_STATE_HOME/tablet-favorites.json" >/dev/null
  done
  tap_at '.drawer'; expect '.menu=="" and (.loaded|not) and (.metrics|not)'
  echo "$width: pages, connection tabs, Settings-only metrics, drawer toggle, search and folder rename passed"
  overview
  center 1; tap
  expect '.menu=="" and .ws[1].active and (.ws[1].windows|length)==0'
  alacritty --title target -e sleep 65 > "$HOME/target.log" 2>&1 &
  expect '.ws[1].windows[0].title=="target"'
  target=$(jq '.ws[1].windows[0].id' <<<"$state")
  overview
  center 0; tap
  expect '.menu=="" and .ws[0].windows[0].focused'
  overview
  center 1
  printf 'drag\n' >&"${PAD[1]}"
  expect ".pressed==$target"
  dx=$(jq '.cells[2].x-.cells[1].x' <<<"$state")
  dy=$(jq '.cells[2].y-.cells[1].y' <<<"$state")
  printf 'move %d %d\n' "$dx" "$dy" >&"${PAD[1]}"
  expect '.drop==3'
  printf 'drag\n' >&"${PAD[1]}"
  expect ".menu==\"Overview\" and .ws[2].windows[0].id==$target and .ws[0].active"
  # The destination list shows the moved window, not the focused survivor.
  cursor set "$(jq '.cells[5].right-44' <<<"$state")" "$(jq '.cells[5].top+68' <<<"$state")"
  tap; expect ".closeId==$target and .ws[2].windows[0].id==$target"
  tap; expect '([.ws[].windows[].title]==["survivor"]) and .ws[0].active'
  # The bar toggle is the overview's only explicit dismiss control.
  cursor set 24 24; tap; expect '.menu==""'
  echo "$width: switch, focus, drag, confirm close, toggle passed"
done
if grep -E '(ERROR|CRITICAL).*qml|ReferenceError|TypeError|SyntaxError|Failed to load configuration|Binding loop|Invalid Sway tree|Cannot assign|is not a type' "$HOME/orla.log"; then exit 1; fi
TEST
then
  tail -n 30 "$work"/*.log >&2
  exit 1
fi
