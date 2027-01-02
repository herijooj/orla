#!/usr/bin/env bash
# Standalone stevia-ink package, default layout, synthetic GTK field only.
set -euo pipefail
export STEVIA=${1:?pass the path to the stevia-ink package}
export POINTER=${2:-$(orla profile | jq -er '.commands.pointer[0]')}
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET SWAYSOCK I3SOCK DBUS_SESSION_BUS_ADDRESS DBUS_SYSTEM_BUS_ADDRESS XAUTHORITY
work=$(mktemp -d)
# D-Bus helpers can take a moment to unmount their private portal directories.
cleanup() {
  for attempt in {1..10}; do
    rm -rf --one-file-system "$work" 2>/dev/null && return
    sleep .1
  done
  rm -rf --one-file-system "$work"
}
trap cleanup EXIT
export HOME=$work XDG_RUNTIME_DIR=$work/run XDG_CONFIG_HOME=$work/config XDG_DATA_HOME=$work/data XDG_CACHE_HOME=$work/cache XDG_STATE_HOME=$work/state
mkdir -m700 "$XDG_RUNTIME_DIR"
cd "$work"
export WLR_BACKENDS=headless WLR_RENDERER=pixman QT_QUICK_BACKEND=software GDK_BACKEND=wayland GSK_RENDERER=cairo GTK_IM_MODULE=wayland GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1
printf 'output * mode 1280x800\nxwayland disable\nseat seat0 fallback true\n' > sway.conf
timeout 45 dbus-run-session -- bash -eu <<'SESSION'
sway -c "$HOME/sway.conf" >sway.log 2>&1 & compositor=$!
trap 'kill "$compositor" 2>/dev/null || true' EXIT
for i in {1..50}; do
  sockets=("$XDG_RUNTIME_DIR"/sway-ipc.*.sock "$XDG_RUNTIME_DIR"/wayland-?)
  if [[ -S ${sockets[0]} && -S ${sockets[1]} ]]; then break; fi
  sleep .1
done
[[ -S ${sockets[0]} && -S ${sockets[1]} ]]
export SWAYSOCK=${sockets[0]} WAYLAND_DISPLAY=${sockets[1]##*/} QT_QPA_PLATFORM=wayland
POS_DEBUG=force-show WAYLAND_DEBUG=1 "$STEVIA/bin/phosh-osk-stevia" >stevia.log 2>&1 &
sleep .9
zenity --entry --text=Test >answer 2>gtk.log & field=$!
sleep 1.2
coproc PAD { "$POINTER"; }
sleep .25
click() {
  swaymsg -q "seat seat0 cursor set $1 $2"
  sleep .1
  swaymsg -q 'seat seat0 cursor press button1'
  sleep "${3:-.08}"
  swaymsg -q 'seat seat0 cursor release button1'
  sleep .35
}
click "${PEN_X:-382}" 773 # pen key immediately after the globe
sleep .6
grep -q 'get_layer_surface.*orla-ink-preview' stevia.log
grep -q 'set_size(0, 200)' stevia.log
click 125 624 # English
draw() {
  swaymsg -q "seat seat0 cursor set ${1:-180} ${2:-660}"
  sleep .15
  for cmd in 'move 1 1' drag 'move 0 15' 'move 0 15' 'move 0 20' 'move 0 15' 'move 20 0' 'move 20 0' 'move 20 0' drag; do
    printf '%s\n' "$cmd" >&"${PAD[1]}"
    sleep .04
  done
  sleep .45
}
draw
grep -q 'set_preedit_string("[^" ]' stevia.log
if grep -q 'commit_string(' stevia.log; then echo 'Premature auto-commit' >&2; exit 1; fi
sleep 1
grep -q 'commit_string("[^" ]' stevia.log
draw
sleep 1
grep -q 'commit_string(" [^" ]' stevia.log
# Cancel an in-flight preview before its deadline.
draw
click 110 776 # Clear
sleep 1
[[ $(grep -c 'commit_string(' stevia.log) == 2 ]]
# The hold crosses the auto-commit deadline. Discard only the pending word.
draw
click 1130 776 .9
[[ $(grep -c 'commit_string(' stevia.log) == 2 ]]
if grep -q 'delete_surrounding_text(' stevia.log; then exit 1; fi
# A return to the left, below the accent zone, commits the full line
# before the next stroke's own timeout. It must not send Return.
draw 1060
draw 120 686
[[ $(grep -c 'commit_string(' stevia.log) == 3 ]]
sleep 1
[[ $(grep -c 'commit_string(' stevia.log) == 4 ]]
click 1120 624 # Auto → Manual
draw
sleep 1
[[ $(grep -c 'commit_string(' stevia.log) == 4 ]]
click 1120 624 # Insert
click 1035 776 # Space
click 1130 776 # A tap deletes the space only.
grep -Eiq 'surrounding_text\("l l l ll", 8, 8\)' stevia.log
click 1035 776 # Include trailing whitespace in a single word deletion.
click 1130 776 1.4
grep -q 'delete_surrounding_text(3, 0)' stevia.log
[[ $(grep -c 'delete_surrounding_text(' stevia.log) == 1 ]]
click 1230 776 # Enter accepts the dialog
wait "$field"
[[ -s answer && -n $(<answer) ]]
grep -Eiq '^l l l $' answer || { echo "Unexpected GTK text: $(<answer)"; exit 1; }
grep -Fq 'commit_string(" ")' stevia.log
grep -q 'input_method_v2.*deactivate()' stevia.log
for i in {1..20}; do
  if grep -q 'layer_surface_v1.*destroy()' stevia.log; then break; fi
  sleep .1
done
grep -q 'layer_surface_v1.*destroy()' stevia.log
# Switch fields while the preview is active. The stale timeout must not
# commit the word into the old field or the new one.
zenity --entry --text=Second >second 2>second.log & second=$!
sleep 1
click "${PEN_X:-382}" 773
sleep .6
draw
[[ $(grep -c 'get_layer_surface.*orla-ink-preview' stevia.log) == 2 ]]
commits=$(grep -c 'commit_string(' stevia.log)
# No credentials: an empty disposable dialog explicitly advertising PASSWORD.
zenity --password >/dev/null 2>password.log & password=$!
sleep 1
grep -q 'input_method_v2.*content_type(192, 8)' stevia.log
click "${PEN_X:-382}" 773
sleep .5
[[ $(grep -c 'commit_string(' stevia.log) == "$commits" ]]
[[ $(grep -c 'get_layer_surface.*orla-ink-preview' stevia.log) == 2 ]]
kill "$password" "$second" 2>/dev/null || true
echo 'Stevia handwriting → GTK and password guard passed'
SESSION
