{
  pkgs,
  settings ? {},
  sensors ? false,
  source ? ../shell,
}: let
  defaults = import ./defaults.nix {inherit pkgs sensors;};
  bundle = import ./bundle.nix {
    inherit pkgs source;
    settings = pkgs.lib.recursiveUpdate defaults settings;
  };
in
  pkgs.writeShellApplication {
    name = "orla";
    runtimeInputs = [pkgs.coreutils pkgs.systemd];
    meta = {
      description = "A touch-first shell for Sway";
      license = pkgs.lib.licenses.gpl3Plus;
      platforms = pkgs.lib.platforms.linux;
    };
    text = ''
      config="''${XDG_CONFIG_HOME:-$HOME/.config}/orla"
      state="''${XDG_STATE_HOME:-$HOME/.local/state}"
      export ORLA_PROFILE="''${ORLA_PROFILE:-${bundle}/settings.json}"
      export ORLA_CONFIG="''${ORLA_CONFIG:-$config/settings.json}"
      export TABLET_THEME="''${TABLET_THEME:-$state/orla-theme}"
      export XDG_DATA_DIRS="''${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/exports/share:/var/lib/flatpak/exports/share:${pkgs.morewaita-icon-theme}/share:''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
      if [[ ''${1-} == init ]]; then
        mkdir -p "$config"
        mkdir "$config/shell" || exit 1
        cp -R ${source}/. "$config/shell/"
        chmod -R u+w "$config/shell"
        echo "Editable shell: $config/shell"
        exit 0
      fi
      if [[ ''${1-} == profile ]]; then
        cat "$ORLA_PROFILE"
        exit 0
      fi
      mkdir -p "$state"
      directory=${bundle}
      if [[ -f $config/shell/shell.qml ]]; then directory="$config/shell"; fi
      for zone in /sys/class/thermal/thermal_zone*; do
        if [[ -r $zone/type && $(<"$zone/type") == x86_pkg_temp ]]; then
          export TABLET_CPU_TEMP="$zone/temp"
          break
        fi
      done
      exec ${pkgs.quickshell}/bin/qs -p "''${ORLA_SHELL_DIR:-$directory}/shell.qml" "$@"
    '';
  }
