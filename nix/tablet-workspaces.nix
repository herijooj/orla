pkgs:
pkgs.writeShellApplication {
  name = "tablet-workspaces";
  runtimeInputs = [pkgs.sway pkgs.jq];
  text = ''
    case "$2" in
      next|prev)
        current=$(swaymsg -r -t get_workspaces | jq -er '.[] | select(.focused) | .num')
        if [[ $2 == next ]]; then
          target=$((current % 5 + 1))
        else
          target=$(((current + 3) % 5 + 1))
        fi
        ;;
      [1-5]) target=$2 ;;
      *) exit 1 ;;
    esac
    case "$1" in
      switch) swaymsg "workspace number $target" ;;
      move) swaymsg "move container to workspace number $target; workspace number $target" ;;
      *) exit 1 ;;
    esac
  '';
}
