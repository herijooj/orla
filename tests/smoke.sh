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
for app in Alpha Beta Gamma; do
  printf '[Desktop Entry]\nType=Application\nName=Orla %s\nExec=true\n' "$app" > "$XDG_DATA_HOME/applications/orla-$app.desktop"
done
orla init
if orla init 2>/dev/null; then echo 'init overwrote user files' >&2; exit 1; fi
# Fill the toolbar enough to exercise compact portrait readouts without
# reading the host backlight or running any real device commands.
cat > "$XDG_CONFIG_HOME/orla/settings.json" <<'PROFILE'
{"colors":{"dark":{"bg":"#101010"}},"commands":{
  "status":["echo","50%"],"rotation":["true"],"caffeine":["true"],"theme":["true"],
  "dnd":["true"],"lanmouseToggle":["true"],"lanmouseStatus":["true"]}}
PROFILE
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
# IDs are private to their QML component. Expose geometry only in this copy;
# all actions still enter through the isolated compositor's seat.
awk '/id: arrange$/ {print; print "    readonly property var smokeCanvas: canvas"; print "    readonly property var smokeTargets: targets"; next}1' Arrange.qml > test.qml
mv test.qml Arrange.qml
awk '/id: toolbar$/ {print; print "    readonly property var smokeButtons: [arrangeButton, expandButton, devices]"; print "    readonly property int smokeSpaceCount: spaces.count"; next}1' Bar.qml > test.qml
mv test.qml Bar.qml
awk '/readonly property int toolbarHeight:/ {print; print "        readonly property var smokeBar: strip"; next}
     /readonly property bool oskVisible:/ {print "    property bool oskVisible: false"; next}1' shell.qml > test.qml
mv test.qml shell.qml
cat > probe.qml.inc <<'QML'
        function open(name: string): void { panel.toggle(name) }
        function pinTest(id: string): void { panel.toggleFavorite(id) }
        function keyboard(visible: bool): void { panel.oskVisible = visible }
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
            const cells = [], emptyCells = []
            if (o) for (let i = 0; i <= o.visibleCount; ++i) {
                const p = o.mapToItem(panel.contentItem, o.cellX(i), o.cellY(i))
                cells.push({ x: Math.round(p.x + o.cellWidth / 2), y: Math.round(panel.topHeight + p.y + o.cellHeight / 2),
                    right: Math.round(p.x + o.cellWidth), top: Math.round(panel.topHeight + p.y) })
            }
            if (o) for (let i = 0; i < o.emptyDestinations.length; ++i) {
                const p = o.mapToItem(panel.contentItem, o.emptyCellX(i), o.emptyCellY())
                emptyCells.push({ x: Math.round(p.x + o.emptyCellWidth / 2), y: Math.round(panel.topHeight + p.y + o.emptyCellHeight / 2) })
            }
            const connection = panel.menu === "ConnectionsPanel" ? page.item : null
            const tabs = connection?.smokeTabs
            const drawer = dock.children.find(item => item.objectName === "smokeDrawerButton")
            const a = panel.menu === "Arrange" ? page.item : null
            const canvas = a?.smokeCanvas
            const targets = a?.smokeTargets
            const awindows = canvas ? a.windows.map(win => {
                const r = a.area(win.rect)
                return { id: win.id, point: point(canvas, r.x + r.width / 2, r.y + r.height / 2) }
            }) : []
            const lines = canvas ? a.dividers.map(line => {
                const r = a.area(line)
                return { axis: line.axis, point: point(canvas, r.x + r.width / 2, r.y + r.height / 2) }
            }) : []
            const buttons = panel.statusBar.smokeBar.smokeButtons
            const centers = buttons.map(b => {
                const p = b.mapToItem(panel.statusBar.contentItem, b.width / 2, b.height / 2)
                return [Math.round(p.x), Math.round(p.y)]
            })
            return JSON.stringify({ width: panel.width, menu: panel.menu, top: panel.topHeight,
                favorites: panel.favorites, tasks: dock.groups.map(group => group.key), dropIndex: dock.dropIndex,
                hits: panel.menu === 'Search' ? page.item?.matches.length : null,
                arrangeButton: centers[0], expand: centers[1], devicesX: centers[2][0], unit: buttons[0].width, fullscreen: panel.isFullscreen,
                arrange: a ? { selected: a.selectedId, busy: a.busy, gesture: !!a.gesture, mode: a.mode, drop: a.drop,
                    edge: a.edge, edges: canvas ? { up: point(canvas, canvas.width / 2, 20),
                        left: point(canvas, 20, canvas.height / 2) } : null,
                    swap: a.swapId, windows: awindows, lines,
                    targets: targets.children.filter(child => child.num !== undefined).map(child => ({ num: child.num,
                        point: point(child, child.width / 2, child.height / 2) })) } : null,
                peeking: panel.peeking, tile: panel.ui.tile, control: panel.ui.control, loaded: page.status === Loader.Ready && !!page.item,
                metrics: footer.active || !!footer.item || footer.height > 0,
                metricsLoaded: footer.status === Loader.Ready && !!footer.item,
                connection: connection?.smokeTabItem ? (connection.bluetooth ? "Bluetooth" : "Wi-Fi") : null,
                tabs: tabs ? [0.25, 0.75].map(f => point(tabs, tabs.width * f, tabs.height / 2)) : [],
                drawer: dock.visible && drawer ? point(drawer, drawer.width / 2, drawer.height / 2) : null,
                bg: panel.settings.colors.dark.bg,
                centered: dock.x * 2 + dock.width === panel.width, tree: panel.settings.commands.tree.length,
                ws: panel.workspaceTree.workspaces, visibleWs: o?.visibleWorkspaces.map(ws => ws.num),
                emptyWs: o?.emptyDestinations.map(ws => ws.num), emptyCells, spaceCount: panel.statusBar.smokeBar.smokeSpaceCount,
                cells, drop: o?.drop, closeId: o?.closeId, pressed: o?.pressedId, dragging: o?.dragging, pointer: o?.pointer })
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
if ! timeout 120 dbus-run-session --config-file="$work/dbus.conf" -- bash -eu -o pipefail <<'TEST'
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
sway(){ swaymsg -s "$SWAYSOCK" "$@"; }
# Inspect Sway itself, rather than relying on the shell's cached projection.
expect_tree(){
  local tree
  for i in {1..45}; do
    tree=$(sway -rt get_tree)
    if jq -e "$1" <<<"$tree" >/dev/null 2>&1; then return; fi
    sleep .1
  done
  echo "Expected Sway tree: $1" >&2
  jq -c '[.. | objects | select(.app_id? == "Alacritty") | {id,name,rect,focused}]' <<<"$tree" >&2
  exit 1
}
cursor(){ sway "seat seat0 cursor $*" >/dev/null; }
center(){ cursor set "$(jq -r ".cells[$1].x" <<<"$state")" "$(jq -r ".cells[$1].y" <<<"$state")"; }
tap(){ cursor press button1; cursor release button1; }
# Wait for Qt to observe both ends of each virtual-pointer gesture.
drag_at(){
  local x1=$1 y1=$2 x2=$3 y2=$4 condition=$5
  cursor set "$x1" "$y1"
  printf 'drag\n' >&"${PAD[1]}"
  expect '.arrange.gesture'
  printf 'move %d %d\n' "$((x2-x1))" "$((y2-y1))" >&"${PAD[1]}"
  expect "$condition"
  printf 'drag\n' >&"${PAD[1]}"
  expect '(.arrange.gesture|not)'
}
tap_at(){
  local x y
  read -r x y < <(jq -er "$1 | @tsv" <<<"$state")
  cursor set "$x" "$y"; tap
}
expect_page(){
  local metrics='.metrics|not'
  if [[ $1 == Settings ]]; then metrics='.metrics and .metricsLoaded'; fi
  expect ".width==$width and .menu==\"$1\" and .loaded and .centered and .top==48 and .unit>=48 and ($metrics)"
}
overview(){ ipc overview; sleep .3; expect '.menu=="Overview" and (.cells|length)==6'; }
expect '.bg=="#101010" and .tree>0 and (.ws|length)==5'
alacritty --title survivor -e sleep 180 > "$HOME/survivor.log" 2>&1 &
expect '.ws[0].windows[0].title=="survivor"'
for width in ${ORLA_TEST_WIDTHS-1536 1024}; do
  if [[ $width == 1024 ]]; then swaymsg -s "$SWAYSOCK" 'output HEADLESS-1 transform 90' >/dev/null; fi
  for page in Overview Arrange Settings Levels ConnectionsPanel Audio Guide Tools Power Touchpad Windows Keys; do
    ipc open "$page"
    expect_page "$page"
    if [[ $page == ConnectionsPanel ]]; then
      expect '.connection=="Wi-Fi"'
      tap_at '.tabs[1]'; expect '.connection=="Bluetooth" and (.metrics|not)'
      tap_at '.tabs[0]'; expect '.connection=="Wi-Fi" and (.metrics|not)'
    fi
    ipc dismiss
  done
  # The Super binding reveals the bar and dock without opening a menu, and
  # they stay until explicitly dismissed.
  ipc reveal
  expect '.peeking and .menu=="" and .drawer!=null'
  sleep 2
  expect '.peeking and .menu=="" and .drawer!=null'
  cursor set 700 500; tap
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
  alacritty --title target -e sleep 180 > "$HOME/target.log" 2>&1 &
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

  # Check the two toolbar actions independently with real tiled clients.
  alacritty --title arrange-peer -e sleep 180 > "$HOME/arrange-peer.log" 2>&1 &
  expect '([.ws[0].windows[].title] | sort)==["arrange-peer","survivor"]'
  survivor=$(jq -r '.ws[0].windows[] | select(.title=="survivor") | .id' <<<"$state")
  peer=$(jq -r '.ws[0].windows[] | select(.title=="arrange-peer") | .id' <<<"$state")
  cursor set 24 8; tap; expect '.drawer!=null and .top==48'
  tap_at '.expand'; expect '.fullscreen and .menu==""'
  # Top-layer surfaces can report visible but be hidden behind fullscreen.
  # Simulate the keyboard signal and prove the dock actually receives taps.
  ipc keyboard true
  cursor set 24 8; tap; expect '.fullscreen and .drawer!=null'
  tap_at '.drawer'; expect_page Apps
  tap_at '.drawer'; expect '.fullscreen and .menu==""'
  ipc keyboard false
  ipc dismiss; cursor set 24 8; tap; expect '.drawer!=null'
  tap_at '.expand'; expect '(.fullscreen|not) and .menu==""'
  cursor set 24 8; tap; expect '.drawer!=null'
  tap_at '.arrangeButton'; expect '.menu=="Arrange" and .loaded and (.fullscreen|not)'
  expect '.menu=="Arrange" and (.arrange.busy|not) and (.arrange.windows|length)==2 and (.arrange.lines|length)>0 and (.arrange.targets|length)==5'
  expect_tree "[.. | objects | select(.id? == $survivor or .id? == $peer) | .fullscreen_mode] | length==2 and all(.==0)"

  # Selection is local to the page; tapping must not focus/swap a Sway view.
  tap_at ".arrange.windows[] | select(.id==$survivor) | .point"
  expect ".arrange.selected==$survivor"
  expect_tree "[.. | objects | select(.id? == $survivor) | .focused] == [false]"

  read -r x1 y1 < <(jq -er ".arrange.windows[] | select(.id==$survivor) | .point | @tsv" <<<"$state")
  read -r x2 y2 < <(jq -er ".arrange.windows[] | select(.id==$peer) | .point | @tsv" <<<"$state")
  before=$(sway -rt get_tree | jq -c "[.. | objects | select(.id? == $survivor or .id? == $peer) | {id,rect}] | sort_by(.id)")
  drag_at "$x1" "$y1" "$x2" "$y2" ".arrange.mode==\"move\" and .arrange.swap==$peer"
  expect_tree "([.. | objects | select(.id? == $survivor) | .rect][0]) == $(jq -c ".[] | select(.id==$peer) | .rect" <<<"$before") and ([.. | objects | select(.id? == $peer) | .rect][0]) == $(jq -c ".[] | select(.id==$survivor) | .rect" <<<"$before")"
  expect '(.arrange.busy|not) and (.arrange.lines|length)>0'

  # Drag the actual divider, then compare Sway's geometry, not a UI flag.
  read -r axis x1 y1 < <(jq -er '.arrange.lines[0] | [.axis, .point[]] | @tsv' <<<"$state")
  before=$(sway -rt get_tree | jq -c "[.. | objects | select(.id? == $survivor) | .rect][0]")
  x2=$x1; y2=$y1
  if [[ $axis == x ]]; then x2=$((x1+40)); else y2=$((y1+40)); fi
  drag_at "$x1" "$y1" "$x2" "$y2" '.arrange.mode=="resize"'
  expect_tree "([.. | objects | select(.id? == $survivor) | .rect][0]) != $before"
  expect '(.arrange.busy|not) and (.arrange.windows|length)==2'

  # Moving to an edge should reorient the layout on the same output.
  edge=up; newaxis=y; layout=splitv
  if [[ $axis == y ]]; then edge=left; newaxis=x; layout=splith; fi
  read -r x1 y1 < <(jq -er ".arrange.windows[] | select(.id==$peer) | .point | @tsv" <<<"$state")
  read -r x2 y2 < <(jq -er ".arrange.edges.$edge | @tsv" <<<"$state")
  drag_at "$x1" "$y1" "$x2" "$y2" ".arrange.mode==\"move\" and .arrange.edge==\"$edge\""
  expect_tree "[.. | objects | select(.type? == \"workspace\" and .num==1 and .layout==\"$layout\") | .. | objects | select(.id? == $survivor or .id? == $peer)] | length==2"
  expect "(.arrange.busy|not) and (.arrange.windows|length)==2 and ([.arrange.lines[].axis] == [\"$newaxis\"])"

  read -r x1 y1 < <(jq -er ".arrange.windows[] | select(.id==$peer) | .point | @tsv" <<<"$state")
  read -r x2 y2 < <(jq -er '.arrange.targets[] | select(.num==3) | .point | @tsv' <<<"$state")
  drag_at "$x1" "$y1" "$x2" "$y2" '.arrange.mode=="move" and .arrange.drop==3'
  expect_tree "[.. | objects | select(.type? == \"workspace\" and .num==3) | .. | objects | select(.id? == $peer)] | length==1"
  expect ".menu==\"Arrange\" and .ws[0].active and .ws[2].windows[0].id==$peer"
  ipc dismiss
  sway "[con_id=$peer] kill" >/dev/null
  expect_tree "[.. | objects | select(.id? == $peer)] | length==0"
  expect '([.ws[].windows[].title]==["survivor"]) and .ws[0].active'
  echo "$width: Expand, Arrange, select, swap, resize, edge and workspace move passed"

  # Create a nested split with a second perpendicular divider. This fixture
  # uses Sway only for setup; the resize itself is another real pointer drag.
  sway "[con_id=$survivor] focus, split v" >/dev/null
  alacritty --title arrange-nested -e sleep 180 > "$HOME/arrange-nested.log" 2>&1 &
  expect '([.ws[0].windows[].title] | sort)==["arrange-nested","survivor"]'
  nested=$(jq -r '.ws[0].windows[] | select(.title=="arrange-nested") | .id' <<<"$state")
  sway "[con_id=$survivor] focus, split h" >/dev/null
  alacritty --title arrange-third -e sleep 180 > "$HOME/arrange-third.log" 2>&1 &
  expect '([.ws[0].windows[].title] | sort)==["arrange-nested","arrange-third","survivor"]'
  third=$(jq -r '.ws[0].windows[] | select(.title=="arrange-third") | .id' <<<"$state")
  expect_tree "[.. | objects | select(.type? == \"workspace\" and .num==1) | .. | objects | select(.layout? == \"splith\" and ([.. | objects | select(.id? == $survivor or .id? == $third)] | length)==2)] | length>0"
  ipc open Arrange
  expect '.menu=="Arrange" and .loaded and (.arrange.busy|not) and (.arrange.windows|length)==3 and ([.arrange.lines[].axis] | unique | sort)==["x","y"]'
  read -r x1 y1 < <(jq -er '.arrange.lines[] | select(.axis=="y") | .point | @tsv' <<<"$state" | head -n1)
  before=$(sway -rt get_tree | jq -c "[.. | objects | select(.id? == $nested) | .rect][0]")
  drag_at "$x1" "$y1" "$x1" "$((y1+35))" '.arrange.mode=="resize"'
  expect_tree "([.. | objects | select(.id? == $nested) | .rect][0]) != $before"
  ipc dismiss
  sway "[con_id=$nested] kill; [con_id=$third] kill" >/dev/null
  expect_tree "[.. | objects | select(.id? == $nested or .id? == $third)] | length==0"
  expect '([.ws[].windows[].title]==["survivor"]) and .ws[0].active'
  echo "$width: nested split resize passed"
done
# The same physical pointer and keyboard must work alongside virtual input.
sway 'output HEADLESS-1 transform normal' >/dev/null
profile="$XDG_CONFIG_HOME/orla/settings.json"
for count in 5 10; do
kill "$shell"; wait "$shell" || true
density=touch; height=48; tile=64; control=56
if [[ $count == 10 ]]; then density=compact; height=30; tile=48; control=40; fi
jq --argjson n "$count" --arg density "$density" '.virtualInput=($n==5) | .density=$density | .extraWorkspaces=($n==10) | .workspaceCount=$n | .commands.desktop=["sh","-c","echo $1 > $HOME/launched","launch"]' "$profile" > "$profile.new"
mv "$profile.new" "$profile"
orla >> "$HOME/orla.log" 2>&1 & shell=$!
expect ".top==0 and .drawer==null and (.ws|length)==$count and .tile==$tile and .control==$control and .ws[0].windows[0].title==\"survivor\""
ipc reveal; expect '.peeking'
cursor set 20 18; tap; expect '.menu=="Overview"'
sleep 2
tap; expect '.menu=="" and .drawer!=null'
sleep 2
expect '.top>0 and .drawer!=null'
cursor set 700 500; tap; expect '.top==0 and .drawer==null'
for page in Overview Arrange Apps Settings Levels ConnectionsPanel Audio Tools Power Windows; do
  ipc open "$page"
  expect ".menu==\"$page\" and .loaded and .top==$height and .drawer!=null and ((.devicesX-(.width/2)|abs)<=1)"
  wtype -s 100 -k Escape -s 100
  expect '.menu=="" and .top==0 and .drawer==null'
done
for name in Alpha Beta Gamma; do ipc pinTest "orla-$name"; done
ipc search
expect '.menu=="Search" and .hits==0 and .drawer!=null and .tasks[:3]==["orla-Alpha","orla-Beta","orla-Gamma"]'
# Drag a pin immediately, before the tablet hold delay. A drag must not launch.
read -r dx dy < <(jq -r '.drawer | @tsv' <<<"$state")
cursor set "$((dx+tile))" "$dy"
printf 'drag\n' >&"${PAD[1]}"
sleep .08
printf 'move %d 0\n' "$((2*tile))" >&"${PAD[1]}"
expect '.dropIndex==2'
printf 'drag\n' >&"${PAD[1]}"
expect '.menu=="Search" and .favorites==["orla-Beta","orla-Gamma","orla-Alpha"] and .tasks[:3]==.favorites'
kill "$shell"; wait "$shell" || true
orla >> "$HOME/orla.log" 2>&1 & shell=$!
expect '.favorites==["orla-Beta","orla-Gamma","orla-Alpha"] and .tasks[:3]==.favorites'
echo "$count workspaces: three pins, immediate drag and persisted order passed"
ipc search; expect '.menu=="Search" and .hits==0'
# Reposition the running terminal without adding it to the saved pins.
cursor set "$((dx+4*tile))" "$dy"
printf 'drag\n' >&"${PAD[1]}"
sleep .08
printf 'move %d 0\n' "$((-3*tile))" >&"${PAD[1]}"
expect '.dropIndex==0'
printf 'drag\n' >&"${PAD[1]}"
expect '.tasks[0]=="Alacritty" and .favorites==["orla-Beta","orla-Gamma","orla-Alpha"]'
cursor press button3; cursor release button3
expect '.favorites[-1]=="Alacritty"'
cursor press button3; cursor release button3
expect '.menu=="Search" and (.favorites|length)==3'
echo "$count workspaces: running task drag and right-click pin/unpin passed"
wtype 'orla beta' -s 250 -k Return -s 150
expect '.menu==""'
grep -qx orla-Beta "$HOME/launched"
rm "$HOME/launched"
ipc search; expect '.menu=="Search"'
wtype -s 100 'orla ' -s 150 -k Down -s 100 -k Return -s 150
expect '.menu==""'
grep -qx orla-Beta "$HOME/launched"
ipc search; expect '.menu=="Search"'; wtype -s 100 -k Escape -s 100; expect '.menu==""'
ipc overview; expect ".menu==\"Overview\" and (.cells|length)==$((count+1)) and .cells[$count].y<1024"
for name in Alpha Beta Gamma; do ipc pinTest "orla-$name"; done
expect '.favorites==[]'
echo "$count workspaces: centered controls, sticky chrome, dock, search, launch and panel Escape passed"
done
sway 'workspace number 11' >/dev/null
expect '.ws[10].active and (.cells|length)==12'
echo 'Additional workspace passed'
# Hide empty workspace cards in the overview without removing bar shortcuts.
jq '.hideEmptyWorkspaces=true' "$profile" > "$profile.new"
mv "$profile.new" "$profile"
kill "$shell"; wait "$shell" || true
orla >> "$HOME/orla.log" 2>&1 & shell=$!
sleep .3
ipc overview
expect '.visibleWs == [1,11] and (.cells|length)==3 and .spaceCount==11 and (.emptyWs|length)==9'
# Drag the surviving window to an empty destination without moving the cards.
center 0
printf 'drag\n' >&"${PAD[1]}"
expect '.pressed>0'
read -r x y < <(jq -r '.emptyCells[0] | [.x,.y] | @tsv' <<<"$state")
read -r x1 y1 < <(jq -r '.cells[0] | [.x,.y] | @tsv' <<<"$state")
printf 'move %d %d\n' "$((x-x1))" "$((y-y1))" >&"${PAD[1]}"
expect '.drop==2 and .dragging'
printf 'drag\n' >&"${PAD[1]}"
expect '.ws[1].windows[0].title=="survivor" and (.dragging|not)'
echo 'Empty workspace cards hidden; bar shortcuts and empty drag targets retained'
if grep -E '(ERROR|CRITICAL).*qml|ReferenceError|TypeError|SyntaxError|Failed to load configuration|Binding loop|Invalid Sway tree|Cannot assign|is not a type' "$HOME/orla.log"; then exit 1; fi
TEST
then
  tail -n 30 "$work"/*.log >&2
  exit 1
fi
