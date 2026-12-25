pkgs:
pkgs.writeShellApplication {
  name = "tablet-workspaces";
  runtimeInputs = [pkgs.sway pkgs.jq pkgs.util-linux];
  text = ''
    # Serialize concurrent callers so rapid taps cannot race.
    if [[ $1 != reorder ]]; then
      exec 9>"''${XDG_RUNTIME_DIR:-/tmp}/tablet-workspaces.lock"
      flock -x 9
    fi
    case "$1" in
      send)
        # $2 = workspace number, $3 = container id. Stay on the source
        # workspace: a layer holding keyboard focus makes Sway follow a
        # moved container, so switch back explicitly.
        prev=$(swaymsg -r -t get_workspaces | jq -r '.[] | select(.focused) | .num')
        swaymsg "[con_id=''${3:?}] move container to workspace number $2"
        swaymsg "workspace --no-auto-back-and-forth number $prev"
        ;;
      switch|move)
        case "$2" in
          next|prev)
            read -r current count < <(swaymsg -r -t get_workspaces | jq -r '
              [.[] | select(.num >= 1)] as $ws
              | "\($ws[] | select(.focused) | .num) \($ws | length)"')
            if [[ $2 == next ]]; then
              target=$((current % count + 1))
            else
              target=$(((current + count - 2) % count + 1))
            fi
            ;;
          end)
            # Already on an empty last workspace: "+" is a no-op.
            last_empty=$(swaymsg -r -t get_workspaces | jq -r '
              [.[] | select(.num >= 1)] | sort_by(.num) | last
              | if .focused and .representation == null then 1 else 0 end')
            [ "$last_empty" = 1 ] && exit 0
            count=$(swaymsg -r -t get_workspaces | jq '[.[] | select(.num >= 1)] | length')
            target=$((count + 1)) ;;
          [0-9]*) target=$2 ;;
          *) exit 1 ;;
        esac
        if [[ $1 == switch ]]; then
          swaymsg "workspace number $target"
        else
          swaymsg "move container to workspace number $target; workspace number $target"
        fi
        ;;
      *) exit 1 ;;
    esac
  '';
}
