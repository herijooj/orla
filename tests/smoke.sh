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
# Exercise both the decoded image and the failed-image initial without an icon theme.
printf '%s\n' '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><circle cx="16" cy="16" r="12"/></svg>' > "$work/icon.svg"
printf 'Icon=%s/icon.svg\n' "$work" >> "$XDG_DATA_HOME/applications/orla-Alpha.desktop"
printf 'Icon=%s/missing.svg\n' "$work" >> "$XDG_DATA_HOME/applications/orla-Beta.desktop"
orla init
if orla init 2>/dev/null; then echo 'init overwrote user files' >&2; exit 1; fi
# Fill the toolbar enough to exercise compact portrait readouts without
# reading the host backlight or running any real device commands.
cat > "$XDG_CONFIG_HOME/orla/settings.json" <<'PROFILE'
{"notifications":true,"colors":{"dark":{"bg":"#101010"}},"commands":{
  "status":["echo","50%"],"rotation":["true"],"caffeine":["true"],"theme":["true"],
  "dnd":["true"]}}
PROFILE
# Include new components even before Git-based flakes pick them up.
cp -R "$(dirname "$0")/../shell/." "$XDG_CONFIG_HOME/orla/shell/"
cd "$XDG_CONFIG_HOME/orla/shell"
# Test-only route selection and probes on the disposable user copy. Tab and
# drawer clicks still go through the headless compositor.
awk '/id: connections$/ {print; print "    readonly property var smokeTabItem: content.item"; print "    readonly property var smokeTabs: tabs"; next}1' ConnectionsPanel.qml > test.qml
mv test.qml ConnectionsPanel.qml
awk '/id: tray$/ {print; print "    readonly property var smokeExpand: expandButton"; next}
/accessibleLabel: "Applications"$/ {print; print "        objectName: \"smokeDrawerButton\""; next}1' Dock.qml > test.qml
mv test.qml Dock.qml
awk '/id: drawer$/ {print; print "    property alias smokeField: field.text"; next}
     /delegate: Image \{$/ {print; print "    objectName: drawer.byId.get(modelData)?.name || \"\""; next}1' Apps.qml > test.qml
mv test.qml Apps.qml
# IDs are private to their QML component. Expose geometry only in this copy;
# all actions still enter through the isolated compositor's seat.
awk '/id: toolbar$/ {print; print "    readonly property var smokeDevices: devices"; print "    readonly property int smokeSpaceCount: spaces.count"; print "    readonly property var smokeLayout: spaces.currentItem?.smokeSize"; print "    readonly property var smokePlus: [plusButton.width, plusButton.height, plusFrame.width, plusFrame.height, plusButton.size, plusButton.visible]"; next}
/id: slot$/ {print; print "            readonly property var smokeSize: [miniature.width, miniature.height]"; next}1' Bar.qml > test.qml
mv test.qml Bar.qml
awk '/readonly property int toolbarHeight:/ {print; print "        readonly property var smokeBar: strip.item"; next}
     /readonly property bool oskVisible:/ {print "    property bool oskVisible: false"; next}1' shell.qml > test.qml
mv test.qml shell.qml
# Simulate an external keyboard's exclusive zone without revealing chrome.
awk '/property string menu: ""$/ {print; print "    property bool smokeKeyboardZone: false"; next}
     /exclusiveZone: !isFullscreen && inputPanel/ {print; print "    property PanelWindow smokeKeyboard: PanelWindow {"; print "        anchors { left: true; right: true; bottom: true }"; print "        visible: panel.smokeKeyboardZone; implicitHeight: 300; exclusiveZone: 300"; print "    }"; next}
     /interval: 700; running: panel.watchOsk/ {print "        interval: 700; running: false; repeat: true; triggeredOnStart: true"; next}1' shell.qml > test.qml
mv test.qml shell.qml
cat > probe.qml.inc <<'QML'
        function open(name: string): void { panel.toggle(name) }
        function pinTest(id: string): void { panel.toggleFavorite(id) }
        function keyboard(visible: bool): void { panel.oskVisible = visible }
        function smokeFocusless(): void {
            const copy = JSON.parse(JSON.stringify(panel.workspaceTree.rawTree))
            const active = panel.workspaceTree.workspaces.find(row => row.active)?.num
            function clearFocus(node) {
                node.focused = false
                node.focus = []
                if (node.type === "workspace" && node.num === active) node.focused = true
                for (const child of (node.nodes ?? []).concat(node.floating_nodes ?? [])) clearFocus(child)
            }
            clearFocus(copy)
            panel.workspaceTree.inspect(copy)
        }
        function smokeZone(visible: bool): void { panel.smokeKeyboardZone = visible }
        function smokeKeyboard(visible: bool): void { panel.smokeKeyboardZone = visible; oskPoll.detected = visible }
        function seedSearch(text: string): void { panel.searchSeed = text; panel.menu = "Search" }
        function drawerIcons(): bool {
            let ready = false, fallback = false
            function visit(item) {
                if (item.objectName === "Orla Alpha" && item.asynchronous && item.status === Image.Ready)
                    ready = !item.children[0].visible
                if (item.objectName === "Orla Beta" && item.status === Image.Error)
                    fallback = item.children[0].visible && item.children[0].text === "O"
                for (const child of item.children) visit(child)
            }
            if (page.item) visit(page.item)
            return ready && fallback
        }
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
            const tray = dock.item
            const drawer = tray?.children.find(item => item.objectName === "smokeDrawerButton")
            const expand = tray?.smokeExpand
            const bar = panel.statusBar.smokeBar
            const devices = bar?.smokeDevices
            return JSON.stringify({ width: panel.width, height: panel.height, menu: panel.menu, top: panel.topHeight,
                keyboardIndex: page.item?.keyboardIndex, pending: page.item?.pending,
                alerts: panel.alerts?.live.length, history: panel.alerts?.history.length, popup: panel.alerts?.visible, alertHeight: panel.alerts?.height, alertWidth: panel.alerts?.width, alertRight: panel.screen.width, alertTop: panel.alerts?.margins.top,
                edge: splits.edge, returnHandle: splits.returnHandle.visible, splits: splits.lines, handles: splits.handles, opened: splits.opened, moving: splits.moving,
                favorites: panel.favorites, tasks: tray?.groups.map(group => group.key) ?? [], dropIndex: tray?.dropIndex ?? -1,
                dockLoaded: !!tray, barLoaded: !!bar, mapped: panel.visible,
                dockHeight: dock.height, dockBottom: dock.y + dock.height,
                hits: panel.menu === 'Search' ? page.item?.matches.length : null,
                searchQuery: panel.menu === 'Search' ? page.item?.query : null,
                expand: expand ? point(expand, expand.width/2, expand.height/2) : null,
                devicesX: devices ? Math.round(devices.x + devices.width/2) : null, unit: devices?.unit, fullscreen: panel.isFullscreen,
                pill: panel.revealPill.visible, captures: panel.menuFocus, peeking: panel.peeking, keyFocus: keyCapture.activeFocus, tile: panel.ui.tile, control: panel.ui.control, loaded: page.status === Loader.Ready && !!page.item,
                metrics: footer.active || !!footer.item || footer.height > 0,
                metricsLoaded: footer.status === Loader.Ready && !!footer.item,
                popupWidth: popup.width, popupHeight: popup.height,
                connection: connection?.smokeTabItem ? (connection.bluetooth ? "Bluetooth" : "Wi-Fi") : null,
                tabs: tabs ? [0.25, 0.75].map(f => point(tabs, tabs.width * f, tabs.height / 2)) : [],
                drawer: dock.visible && drawer ? point(drawer, drawer.width / 2, drawer.height / 2) : null,
                bg: panel.settings.colors.dark.bg,
                centered: dock.x * 2 + dock.width === panel.width, tree: panel.settings.commands.tree.length,
                ws: panel.workspaceTree.workspaces, visibleWs: o?.visibleWorkspaces.map(ws => ws.num),
                emptyWs: o?.emptyDestinations.map(ws => ws.num), emptyCells, spaceCount: bar?.smokeSpaceCount,
                mini: bar?.smokeLayout, plus: bar?.smokePlus,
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
if ! timeout 360 dbus-run-session --config-file="$work/dbus.conf" -- bash -eu -o pipefail <<'TEST'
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
tap_at(){
  local x y
  read -r x y < <(jq -er "$1 | @tsv" <<<"$state")
  cursor set "$x" "$y"; tap
}
expect_page(){
  local metrics='.metrics|not'
  if [[ $1 == Settings ]]; then metrics='.metrics and .metricsLoaded and .popupWidth==352 and .popupHeight>3*.control'; fi
  if [[ $1 == Power ]]; then metrics='(.metrics|not) and .popupWidth==400 and .popupHeight==4*.control+2'; fi
  if [[ $1 == SystemPanel || $1 == Tools ]]; then metrics='(.metrics|not) and .popupWidth==400 and .popupHeight>=3*.control+2 and .popupHeight<=6*.control+2'; fi
  expect ".width==$width and .menu==\"$1\" and .loaded and .centered and .top==48 and .unit>=48 and ($metrics)"
}
overview(){ ipc overview; sleep .3; expect '.menu=="Overview" and (.cells|length)==6'; }
expect '.bg=="#101010" and .tree>0 and (.ws|length)==5'
notify-send -t 900 'Orla test' 'Body'
expect '.alerts==1 and .popup and .alertHeight>40 and .history==1'
expect '.alerts==0 and (.popup|not)'
ipc toggleDnd; test "$(ipc dnd)" = true
notify-send 'Silent'; expect '.history==2 and .alerts==0'
notify-send -u critical -t 800 'Critical'; expect '.alerts==1'; expect '.alerts==0'
ipc toggleDnd; test "$(ipc dnd)" = false
ipc history; expect '.menu=="History"'; ipc dismiss
notify-send -t 1000 -h string:x-canonical-private-synchronous:volume Volume '55%'
notify-send -t 1000 -h string:x-canonical-private-synchronous:volume Volume '60%'
expect '.alerts==1 and .history==3'; expect '.alerts==0 and (.popup|not)'
notify-send -t 5000 -A default=Mount 'Removable storage' 'Choose an action' > "$HOME/action" & notice=$!
expect '.alerts==1 and .alertWidth==352 and .alertHeight>90'
cursor set "$(jq '.width-180' <<<"$state")" "$(jq '.alertTop+.alertHeight-30' <<<"$state")"; tap
wait "$notice"; grep -qx default "$HOME/action"
expect '.alerts==0'
echo 'Notifications, actions, DND, critical alerts, history and OSD replacement passed'
alacritty --title survivor -e sleep 180 > "$HOME/survivor.log" 2>&1 &
expect '.ws[0].windows[0].title=="survivor"'
for width in ${ORLA_TEST_WIDTHS-1536 1024}; do
  if [[ $width == 1024 ]]; then swaymsg -s "$SWAYSOCK" 'output HEADLESS-1 transform 90' >/dev/null; fi
  for page in Overview Settings Levels ConnectionsPanel Audio Guide SystemPanel Tools Power Touchpad Keys; do
    ipc open "$page"
    expect_page "$page"
    if [[ $page == ConnectionsPanel ]]; then
      expect '.connection=="Wi-Fi"'
      expect '.popupWidth==560 and .popupHeight==560'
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
  # Use a real input event for the focus transfer, as Super would provide.
  ipc dismiss
  cursor set 24 8; tap
  expect '.peeking and .menu=="" and .drawer!=null and .keyFocus'
  # Typing from the revealed bars opens the dedicated Search panel, not Apps.
  sleep .2
  wtype 'orla'
  expect '.menu=="Search" and .loaded and .hits>0 and .drawer!=null and .top==48'
  ipc toggleChrome
  expect '(.peeking|not) and .menu=="" and .drawer==null'
  # Verify initial-text preservation independently of headless focus routing.
  ipc seedSearch orla
  expect '.menu=="Search" and .loaded and .searchQuery=="orla"'
  ipc toggleChrome
  expect '(.peeking|not) and .menu=="" and .drawer==null'
  ipc reveal
  expect '.peeking and .menu=="" and .drawer!=null'
  cursor set 700 500; tap
  expect '(.peeking|not) and .menu=="" and .drawer==null'
  ipc toggleChrome
  expect '.peeking and .menu=="" and .drawer!=null'
  ipc toggleChrome
  expect '(.peeking|not) and .menu=="" and .drawer==null'
  # Reveal chrome, then open and close the drawer with the dock button.
  cursor set 24 8; tap; expect '.menu=="" and .drawer!=null'
  tap_at '.drawer'; expect_page Apps
  for _ in {1..40}; do [[ $(ipc drawerIcons) == true ]] && break; sleep .05; done
  [[ $(ipc drawerIcons) == true ]] || { echo 'Drawer icon or fallback missing' >&2; exit 1; }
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
  # The magnifier opens Search even from Overview, then toggles it off.
  cursor set "$(jq '.drawer[0]+.tile' <<<"$state")" "$(jq '.drawer[1]' <<<"$state")"; tap; expect '.menu=="Search" and .loaded'
  tap; expect '.menu==""'
  ipc reveal; expect '.top==48'
  if [[ $width == 1536 ]]; then expect '.mini==[35,28]'; else expect '.mini==[22,28]'; fi
  cursor set "$(jq '.unit*1.5|floor' <<<"$state")" 24; tap; expect '.ws[1].active'
  cursor set "$(jq '.unit/2|floor' <<<"$state")" 24; tap; expect '.ws[0].active'
  ipc dismiss
  echo "$width: switch, focus, drag, confirm close, search and workspace layouts passed"

  # Check the two toolbar actions independently with real tiled clients.
  alacritty --title arrange-peer -e sleep 180 > "$HOME/arrange-peer.log" 2>&1 &
  expect '([.ws[0].windows[].title] | sort)==["arrange-peer","survivor"]'
  survivor=$(jq -r '.ws[0].windows[] | select(.title=="survivor") | .id' <<<"$state")
  peer=$(jq -r '.ws[0].windows[] | select(.title=="arrange-peer") | .id' <<<"$state")
  ipc dismiss; expect '(.splits|length)==1'
  # An external OSK exclusive zone can resize Sway without an IPC event.
  before_handle_height=$(jq -r '.handles[0].height' <<<"$state")
  before_handle_cy=$(jq -r '.handles[0].y + (.handles[0].height/2|floor)' <<<"$state")
  # Resize without a visibility notification, as when the poll misses a transition.
  sleep .3
  ipc smokeZone true
  expect "(.handles[0].height < $((before_handle_height - 200))) and ((.handles[0].y + (.handles[0].height/2|floor)) < $((before_handle_cy - 100)))"
  ipc smokeZone false
  expect ".handles[0].height == $before_handle_height"
  handle(){
    read -r sx sy axis < <(jq -r '.handles[0] | [(.x+.width/2|round),(.y+.height/2|round),.axis] | @tsv' <<<"$state")
    cursor set "$sx" "$sy"
  }
  split_menu(){
    # After a layout change Sway may reconfigure the grip again. Aim at
    # its settled coordinates, not the first tree received after the edit.
    sleep .3; expect '(.handles|length)>0'; handle; sleep .08; tap
    expect '.opened==0'
  }
  # Keyboard-only geometry/focus changes must not cancel an open action menu.
  split_menu
  ipc smokeKeyboard true
  expect '.opened==0'
  ipc smokeKeyboard false
  expect_tree "[.. | objects | select(.id? == $survivor) | .rect.height] | .[0] == $before_handle_height"
  expect ".handles[0].height == $before_handle_height"
  ipc dismiss
  tile_button(){
    local tx ty
    read -r tx ty < <(jq -r --argjson id "$1" '.ws[].windows[] | select(.id==$id) | .rect | [(.x+.width/2|round),(.y+.height/2|round)] | @tsv' <<<"$state")
    cursor set "$((tx+$2))" "$ty"
  }
  rotate_split(){
    split_menu
    if [[ $axis == x ]]; then cursor set "$sx" "$((sy-76))"; else cursor set "$((sx-76))" "$sy"; fi
    tap; expect ".opened==-1 and .splits[0].axis!=\"$axis\" and (.splits|length)==1"
  }
  rotate_split; rotate_split
  # Preview only while pressed, and commit once on release.
  slide_action(){
    sleep .25; handle; sleep .08
    printf 'drag\n' >&"${PAD[1]}"; sleep .1
    if [[ $axis == x ]]; then printf 'move 0 %d\n' "$1" >&"${PAD[1]}"; else printf 'move %d 0\n' "$1" >&"${PAD[1]}"; fi
    sleep .15; expect ".splits[0].axis==\"$axis\" and .opened==-1"
    printf 'drag\n' >&"${PAD[1]}"; sleep .1; expect ".opened==-1 and ($2)"
  }
  original_axis=$(jq -r '.splits[0].axis' <<<"$state")
  slide_action -84 ".splits[0].axis!=\"$original_axis\""
  slide_action -84 ".splits[0].axis==\"$original_axis\""
  split_menu; first=$(jq '.splits[0].id' <<<"$state"); tap
  expect ".opened==-1 and .splits[0].other==$first"
  split_menu; tap; expect ".opened==-1 and .splits[0].id==$first"
  sleep .55; handle; sleep .1; printf 'drag\n' >&"${PAD[1]}"; sleep .15
  dimension=width; if [[ $axis == y ]]; then dimension=height; fi
  before=$(jq '.splits[0].before' <<<"$state")
  printf 'move 90 90\n' >&"${PAD[1]}"
  expect_tree ".. | objects | select(.id?==$first) | .rect.$dimension > $before+60"
  expect '.splits[0] | .before > .after+100'
  printf 'move -30 -30\n' >&"${PAD[1]}"
  expect_tree ".. | objects | select(.id?==$first) | .rect.$dimension < $before+75 and .rect.$dimension > $before+50"
  printf 'drag\n' >&"${PAD[1]}"
  expect '.splits[0] | .before > .after+100'
  # Expand from an unequal split and pull the edge back to the original size.
  saved=$(jq '.splits[0].before' <<<"$state")
  sleep .3; handle; sleep .1
  printf 'drag\n' >&"${PAD[1]}"; sleep .1
  if [[ $axis == x ]]; then edge=right; move='1800 0'; back='-60 0'; else edge=bottom; move='0 1800'; back='0 -60'; fi
  printf 'move %s\n' "$move" >&"${PAD[1]}"; sleep .25
  expect '(.fullscreen|not)'
  printf 'drag\n' >&"${PAD[1]}"
  expect ".fullscreen and .returnHandle and .edge==\"$edge\""
  # A layer-shell focus change must not erase the active fullscreen container.
  ipc smokeFocusless
  expect ".fullscreen and .returnHandle and .edge==\"$edge\""
  sleep .25
  if [[ $axis == x ]]; then cursor set "$((width-8))" "$((sy-12))"; else cursor set "$sx" "$((1536*1024/width-8))"; fi
  sleep .1; printf 'drag\n' >&"${PAD[1]}"; sleep .1
  printf 'move %s\n' "$back" >&"${PAD[1]}"; sleep .1; printf 'drag\n' >&"${PAD[1]}"
  expect "(.fullscreen|not) and (.returnHandle|not) and ((.splits[0].before-$saved|abs)<=2)"
  # A tap on the return handle is an equivalent, discoverable exit path.
  sleep .3; handle; sleep .1
  printf 'drag\n' >&"${PAD[1]}"; sleep .1
  printf 'move %s\n' "$move" >&"${PAD[1]}"; sleep .25
  printf 'drag\n' >&"${PAD[1]}"
  expect ".fullscreen and .returnHandle and .edge==\"$edge\""
  read -r rx ry < <(jq -r 'if .edge == "right" then [(.width-8),(.height/2)]
    elif .edge == "left" then [8,(.height/2)]
    elif .edge == "bottom" then [(.width/2),(.height-8)]
    else [(.width/2),8] end | @tsv' <<<"$state")
  cursor set "$rx" "$ry"; tap
  expect "(.fullscreen|not) and (.returnHandle|not) and ((.splits[0].before-$saved|abs)<=2)"
  slide_action 84 '((.splits[0].before-.splits[0].after|abs)<=2)'
  split_menu
  tile_button "$(jq '.splits[0].other' <<<"$state")" -68
  tap; expect '.moving==.splits[0].other'
  cursor set 24 500; tap; expect '.opened==-1 and .moving==0'
  echo "$width: split handle rotation, swap, resize, equalize and move picker passed"
  cursor set 24 8; tap; expect '.drawer!=null and .top==48'
  expect '.expand[1]==.drawer[1] and .expand[0]==.width-1.5*.tile'
  tap_at '.expand'; expect '.fullscreen and (.returnHandle|not) and .menu==""'
  # Top-layer surfaces can report visible but be hidden behind fullscreen.
  # Simulate the keyboard signal and prove the dock actually receives taps.
  ipc keyboard true
  cursor set 24 8; tap; expect '.fullscreen and .drawer!=null'
  tap_at '.drawer'; expect_page Apps
  tap_at '.drawer'; expect '.fullscreen and .menu==""'
  ipc keyboard false
  ipc dismiss; cursor set 24 8; tap; expect '.drawer!=null'
  tap_at '.expand'; expect '(.fullscreen|not) and .menu==""'
  expect '(.splits|length)==1'
  expect_tree "[.. | objects | select(.id? == $survivor or .id? == $peer) | .fullscreen_mode] | length==2 and all(.==0)"

  # Send the peer through the tile's picker to the middle of five slots.
  split_menu; tile_button "$peer" -68; tap; expect ".moving==$peer"
  tile_button "$peer" 0; sleep .15; tap
  expect_tree "[.. | objects | select(.type? == \"workspace\" and .num==3) | .. | objects | select(.id? == $peer)] | length==1"
  expect ".opened==-1 and .ws[0].active and .ws[2].windows[0].id==$peer"
  ipc dismiss
  sway "[con_id=$peer] kill" >/dev/null
  expect_tree "[.. | objects | select(.id? == $peer)] | length==0"
  expect '([.ws[].windows[].title]==["survivor"]) and .ws[0].active'
  echo "$width: Expand, restore and workspace move passed"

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
  expect '([.splits[].axis] | sort)==["x","y"] and (.handles|length)==1 and .handles[0].inner.axis=="x"'
  read -r x1 y1 < <(jq -er '.handles[0] | [(.x|round),(.y|round)] | @tsv' <<<"$state")
  before=$(sway -rt get_tree | jq -c "[.. | objects | select(.id? == $nested) | .rect][0]")
  sleep .25; cursor set "$x1" "$y1"; sleep .1
  printf 'drag\n' >&"${PAD[1]}"; sleep .15
  printf 'move 0 35\n' >&"${PAD[1]}"
  expect ".handles[0].y > $y1+20 and (.handles[0].x|round)==$x1"
  printf 'move 45 25\n' >&"${PAD[1]}"
  expect ".handles[0].x > $x1+20 and .handles[0].y > $y1+40"
  printf 'drag\n' >&"${PAD[1]}"
  expect_tree "([.. | objects | select(.id? == $nested) | .rect][0]) != $before"
  ipc dismiss
  split_menu; tile_button "$nested" 68; tap
  expect '.opened==-1 and (.ws[0].windows|length)==2'
  sway "[con_id=$third] kill" >/dev/null
  expect_tree "[.. | objects | select(.id? == $nested or .id? == $third)] | length==0"
  expect '([.ws[].windows[].title]==["survivor"]) and .ws[0].active'
  echo "$width: nested split resize passed"
done
# The same physical pointer and keyboard must work alongside virtual input.
sway 'output HEADLESS-1 transform normal' >/dev/null
profile="$XDG_CONFIG_HOME/orla/settings.json"
printf '😄 happy smile\n🌙 crescent moon\n' > "$HOME/emoji.txt"
jq --arg file "$HOME/emoji.txt" '.emojiFile=$file | .commands.copyEmoji=["sh","-c","echo $1 > $HOME/copied","copy"] | .commands.caffeineDuration=["sh","-c","echo $1 > $HOME/duration","duration"]' "$profile" > "$profile.new"
mv "$profile.new" "$profile"
for count in 5 10; do
kill "$shell"; wait "$shell" || true
density=touch; height=48; tile=64; control=56; warm=true
if [[ $count == 10 ]]; then density=compact; height=30; tile=48; control=40; warm=false; fi
jq --argjson n "$count" --arg density "$density" '.revealMode=(if $n==5 then "pill" else "none" end) | .virtualInput=($n==5) | .unmapIdleOverlay=true | .density=$density | .extraWorkspaces=($n==10) | .workspaceCount=$n | .commands.desktop=["sh","-c","echo $1 > $HOME/launched","launch"]' "$profile" > "$profile.new"
mv "$profile.new" "$profile"
orla >> "$HOME/orla.log" 2>&1 & shell=$!
expect "(.mapped|not) and .top==0 and .drawer==null and .dockLoaded==$warm and .barLoaded==$warm and (.ws|length)==$count and .tile==$tile and .control==$control and .ws[0].windows[0].title==\"survivor\""
expect '.alertTop==0 and .dockHeight>0'
idleDock=$(jq '.dockHeight' <<<"$state")
cursor set 24 8; tap; sleep .15; expect '(.mapped|not) and (.peeking|not)'
if [[ $density == touch ]]; then
  expect '.pill'
  ipc keyboard true; expect '(.pill|not)'
  ipc toggleKeyboardChrome; expect '.peeking and (.captures|not)'
  ipc toggleKeyboardChrome; expect '(.peeking|not) and (.pill|not)'
  ipc keyboard false; expect '.pill'
  cursor set 768 1019; tap; sleep .1; expect '.pill and (.peeking|not)'
  printf 'drag\n' >&"${PAD[1]}"; sleep .1
  printf 'move 0 -48\n' >&"${PAD[1]}"; sleep .1
  printf 'drag\n' >&"${PAD[1]}"
else
  expect '(.pill|not)'
  notify-send -i "$HOME/icon.svg" -t 1500 'Saved' 'Saved'
  expect '.alerts==1 and .alertWidth==304 and .alertHeight==40'
  for title in Two Three Four; do notify-send -t 900 "$title"; done
  expect '.alerts==4 and .alertHeight==128 and .history==4'
  expect '.alerts==0'
  notify-send -t 5000 -A default=Open 'Report' 'Report: Ready' > "$HOME/compact-action" & notice=$!
  expect '.alerts==1 and .alertHeight>40 and .alertHeight<80'
  # The main overlay can be unmapped; use the notification output.
  sleep .15
  cursor set "$(jq '.alertRight-150' <<<"$state")" "$(jq '.alertTop+20' <<<"$state")"; tap
  wait "$notice"; grep -qx default "$HOME/compact-action"
  expect '.alerts==0'
  ipc toggleChrome
fi
expect '.mapped and .peeking and .dockLoaded and .barLoaded and (.pill|not)'
expect ".alertTop==.top and .top>0 and .dockHeight==$idleDock and .dockBottom==.height"
if [[ $density == compact ]]; then expect '.mini==[20,16]'; else expect '.mini==[35,28]'; fi
cursor set "$((tile*3/2))" "$(jq '.drawer[1]' <<<"$state")"; tap; expect '.menu=="Search" and .loaded'
sleep 2
tap; expect '.menu=="" and .drawer!=null'
sleep 2
expect '.top>0 and .drawer!=null'
cursor set 700 500; tap; expect '.top==0 and .drawer==null'
for page in Overview Apps Settings Levels ConnectionsPanel Audio Tools Power; do
  ipc open "$page"
  expect ".menu==\"$page\" and .loaded and .captures and .top==$height and .drawer!=null and ((.devicesX-(.width/2)|abs)<=1)"
  # Let Sway attach wtype's virtual keyboard before sending the single Escape.
  wtype -s 350 -k Escape -s 100
  expect '.menu=="" and .top==0 and .drawer==null'
done
for name in Alpha Beta Gamma; do ipc pinTest "orla-$name"; done
ipc search
expect '.menu=="Search" and .hits==0 and .drawer!=null and .tasks[:3]==["orla-Alpha","orla-Beta","orla-Gamma"]'
# Drag a pin immediately, before the tablet hold delay. A drag must not launch.
read -r dx dy < <(jq -r '[(.width - (.tasks|length)*.tile + .tile)/2, .drawer[1]] | @tsv' <<<"$state")
cursor set "$dx" "$dy"
printf 'drag\n' >&"${PAD[1]}"
sleep .08
printf 'move %d 0\n' "$((2*tile))" >&"${PAD[1]}"
expect '.dropIndex==2'
printf 'drag\n' >&"${PAD[1]}"
expect '.menu=="Search" and .favorites==["orla-Beta","orla-Gamma","orla-Alpha"] and .tasks[:3]==.favorites'
kill "$shell"; wait "$shell" || true
orla >> "$HOME/orla.log" 2>&1 & shell=$!
expect '.favorites==["orla-Beta","orla-Gamma","orla-Alpha"]'
ipc search; expect '.menu=="Search" and .hits==0 and .tasks[:3]==.favorites'
echo "$count workspaces: three pins, immediate drag and persisted order passed"
# Reposition the running terminal without adding it to the saved pins.
cursor set "$((dx+3*tile))" "$dy"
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
ipc dismiss; expect ".menu==\"\" and .dockLoaded==$warm and .barLoaded==$warm"
ipc search; expect '.menu=="Search" and .tasks[0]=="Alacritty"'
echo "$count workspaces: running task drag, right-click pin/unpin and session order passed"
wtype 'orla beta' -s 250 -k Return -s 150
expect '.menu==""'
grep -qx orla-Beta "$HOME/launched"
rm "$HOME/launched"
ipc search; expect '.menu=="Search"'
wtype -s 100 'orla ' -s 150 -k Down -s 100 -k Return -s 150
expect '.menu==""'
grep -qx orla-Beta "$HOME/launched"
ipc search; expect '.menu=="Search"'; wtype -s 100 -k Escape -s 100; expect '.menu==""'
ipc emoji; expect '.menu=="Emoji"'; wtype -s 100 moon -s 100 -k Return
expect '.menu==""'; grep -qx '🌙' "$HOME/copied"
ipc caffeine; expect '.menu=="Caffeine"'; wtype -s 100 -k Down -k Return
expect '.menu==""'; grep -qx '5 min' "$HOME/duration"
ipc power; expect '.menu=="Power" and .keyboardIndex==0'
wtype -s 150 -k Down; expect '.keyboardIndex==2'
wtype -s 100 -k Right; expect '.keyboardIndex==3'
wtype -s 100 -k Return -s 100; expect '.pending=="logout" and .keyboardIndex==0'
wtype -s 100 -k Return -s 100; expect '.pending=="" and .keyboardIndex==3'
ipc audio; expect '.menu=="Audio" and .keyboardIndex==0'
wtype -s 150 -k Down; expect '.keyboardIndex==1'
ipc dismiss; expect '.menu==""'
for pair in power:Power audio:Audio utilities:SystemPanel guide:Guide; do
  ipc "${pair%:*}"; expect ".menu==\"${pair#*:}\""
  ipc "${pair%:*}"; expect '.menu==""'
  ipc "${pair%:*}"; wtype -s 100 -k Escape -s 100; expect '.menu==""'
done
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
# Compact dynamic profile: the + destination is position N+1, not a fixed slot.
kill "$shell"; wait "$shell" || true
sway 'workspace number 1' >/dev/null
alacritty --title split-left -e sleep 60 > "$HOME/split-left.log" 2>&1 &
alacritty --title split-right -e sleep 60 > "$HOME/split-right.log" 2>&1 &
jq '.dynamicWorkspaces=true' "$profile" > "$profile.new"; mv "$profile.new" "$profile"
orla >> "$HOME/orla.log" 2>&1 & shell=$!
expect '(.splits|length)==1 and (.ws|length)==2 and (.barLoaded|not)'
ipc reveal; expect '.peeking and .spaceCount==2'
expect '.plus[0]==.unit and .plus[1]==30 and .plus[2:4]==.mini and .plus[4]==19 and .plus[5]'
ipc dismiss; expect '(.peeking|not) and (.splits|length)==1'
split_menu
tile_button "$(jq '.splits[0].other' <<<"$state")" -44
tap; expect '.moving==.splits[0].other'
moved=$(jq '.moving' <<<"$state")
sleep .15
tile_button "$moved" 44
# Let the compositor deliver pointer motion to the newly mapped picker.
sleep .1
tap; expect ".ws[0].active and .ws[2].windows[0].id==$moved and (.splits|length)==0"
echo 'Split move to dynamic + passed'
# Turn only the right pair of a flat three-column workspace into rows.
sway 'workspace number 4; layout splith' >/dev/null
open_tile(){
  alacritty --title "$1" -e sleep 60 > "$HOME/$1.log" 2>&1 &
  expect "any(.ws[]; .active and any(.windows[]; .title==\"$1\"))"
}
open_tile flat-A; open_tile flat-B; open_tile flat-C
expect '(.splits|length)==2 and all(.splits[]; .axis=="x")'
sleep .25
read -r sx sy < <(jq -r '.splits[1] | [(.x|round),(.y+.height/2|round)] | @tsv' <<<"$state")
cursor set "$sx" "$sy"; cursor press button3; cursor release button3; expect '.opened==1'
cursor set "$sx" "$((sy-48))"; tap
expect '.opened==-1 and [.splits[].axis]==["x","y"] and .splits[1].x>=.splits[0].x'
echo 'Manual grouping of adjacent tiles passed'
kill "$shell"; wait "$shell" || true
jq '.autoSplit=true' "$profile" > "$profile.new"; mv "$profile.new" "$profile"
sway 'workspace number 5' >/dev/null
orla >> "$HOME/orla.log" 2>&1 & shell=$!
expect '.ws[4].active'
open_tile auto-A; open_tile auto-B
expect '(.splits|length)==1 and .splits[0].axis=="x"'
open_tile auto-C
expect '[.splits[].axis]==["x","y"] and .splits[1].x>=.splits[0].x and .splits[0].before==768'
echo 'Automatic nested split on the focused side passed'
# The outer handle must expose separate controls for both nested leaves.
leaf=$(jq '.ws[4].windows[] | select(.title=="auto-B") | .id' <<<"$state")
split_menu; tile_button "$leaf" 0; tap
expect ".fullscreen and any(.ws[4].windows[]; .id==$leaf and .fullscreen)"
sway "[con_id=$leaf] fullscreen disable; [title=auto-A] focus" >/dev/null
expect '(.fullscreen|not) and (.splits|length)==2'
split_menu; tile_button "$leaf" 44
cursor press button3; cursor release button3
expect '.opened==-1 and (.ws[4].windows|length)==3'
split_menu; tile_button "$leaf" 44; tap
expect '.opened==-1 and ([.ws[4].windows[].title]|sort)==["auto-A","auto-C"]'
ipc reveal; expect '.drawer!=null'
tap_at '[.width-.tile/2,.drawer[1]]'; expect '(.ws[4].windows|length)==1'
echo 'Compact tile and bottom bar single-click close passed'
if grep -E '(ERROR|CRITICAL).*qml|ReferenceError|TypeError|SyntaxError|Failed to load configuration|Binding loop|Invalid Sway tree|Cannot assign|is not a type' "$HOME/orla.log"; then exit 1; fi
TEST
then
  tail -n 30 "$work"/*.log >&2
  exit 1
fi
