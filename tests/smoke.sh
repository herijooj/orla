#!/usr/bin/env bash
# Never send input to an existing compositor or use the user's saved layout.
set -euo pipefail
unset DISPLAY WAYLAND_DISPLAY SWAYSOCK I3SOCK ORLA_CONFIG ORLA_PROFILE ORLA_SHELL_DIR TABLET_THEME
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" XDG_RUNTIME_DIR="$work/run" XDG_STATE_HOME="$work/state" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data"
mkdir -m700 "$XDG_RUNTIME_DIR"
export WLR_BACKENDS=headless WLR_RENDERER=pixman QT_QUICK_BACKEND=software GIO_USE_VFS=local
printf 'output * mode 1536x1024\nxwayland disable\nseat seat0 fallback true\n' > "$work/sway.conf"
orla init
if orla init 2>/dev/null; then echo 'init overwrote user files' >&2; exit 1; fi
printf '{"revealMs":1750,"colors":{"dark":{"bg":"#101010"}}}\n' > "$XDG_CONFIG_HOME/orla/settings.json"
# Add read-only probes to the disposable user copy, not the shipped shell.
cd "$XDG_CONFIG_HOME/orla/shell"
awk '/target: "tablet"/ { print; print "        function probe(): string { return JSON.stringify([panel.width, panel.settings.revealMs, panel.settings.colors.dark.bg, panel.menu, dock.x, dock.width, panel.settings.commands.tree.length,panel.topHeight]) }"; print "        function levels(): void { panel.toggle(\"Levels\") }"; next }1' shell.qml > test.qml
mv test.qml shell.qml
if ! timeout 35 dbus-run-session -- bash -eu -o pipefail <<'TEST'
sway -c "$HOME/sway.conf" > "$HOME/sway.log" 2>&1 & sw=$!
trap 'kill ${shell:-} "$sw" 2>/dev/null || true' EXIT
export SWAYSOCK="$XDG_RUNTIME_DIR/sway-ipc.$UID.$sw.sock"
for i in {1..60}; do [[ -S $SWAYSOCK ]] && break; sleep .1; done
[[ -S $SWAYSOCK ]]
for socket in "$XDG_RUNTIME_DIR"/wayland-*; do if [[ -S $socket ]]; then export WAYLAND_DISPLAY=${socket##*/}; break; fi; done
: "${WAYLAND_DISPLAY:?no isolated display}"
orla > "$HOME/orla.log" 2>&1 & shell=$!
ipc(){ orla ipc call tablet "$1"; }
for i in {1..60}; do if ipc probe 2>/dev/null | grep -q 1750; then break; fi; sleep .1; done
for width in 1536 1024; do
  if [[ $width == 1024 ]]; then swaymsg -s "$SWAYSOCK" 'output HEADLESS-1 transform 90' >/dev/null; sleep .4; fi
  for page in apps overview settings levels; do
    ipc "$page"; sleep .4
    state=$(ipc probe); echo "$state"
    jq -e --argjson width "$width" --arg page "$page" '.[0]==$width and .[1]==1750 and .[2]=="#101010" and (.[3]|ascii_downcase)==$page and .[4]*2+.[5]==$width and .[6]>0 and .[7]==(if $width==1536 then 48 else 96 end)' <<<"$state" >/dev/null
    ipc dismiss
  done
done
! grep -E 'ReferenceError|TypeError|SyntaxError|Failed to load configuration|Binding loop' "$HOME/orla.log"
TEST
then
  tail -n 30 "$work"/*.log >&2
  exit 1
fi
