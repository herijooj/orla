{
  pkgs,
  sensors ? false,
}: let
  inherit (import ./stevia.nix pkgs) kbToggle;
  # Long-lived actions must survive a restart of tablet-shell.service.
  scope = [(bin pkgs.systemd "systemd-run") "--user" "--scope" "--quiet" "--collect" "--"];
  bin = pkg: name: "${pkg}/bin/${name}";
  control = bin pkgs.systemd "systemctl";
  pointer =
    pkgs.runCommandCC "tablet-pointer" {
      nativeBuildInputs = [pkgs.pkg-config pkgs.wayland-scanner];
      buildInputs = [pkgs.wayland];
    } ''
      xml=${pkgs.wlr-protocols}/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml
      wayland-scanner client-header "$xml" pointer.h
      wayland-scanner private-code "$xml" protocol.c
      $CC -O2 -Wall -I. ${./pointer.c} protocol.c $(pkg-config --cflags --libs wayland-client) -o "$out"
    '';
  commands = {
    pointer = [pointer];
    monitor = scope ++ [(bin pkgs.gnome-system-monitor "gnome-system-monitor")];
    disks = scope ++ [(bin pkgs.gnome-disk-utility "gnome-disks")];
    drives = scope ++ [(bin pkgs.nautilus "nautilus")];
    characters = scope ++ [(bin pkgs.gnome-characters "gnome-characters")];
    pick =
      scope
      ++ [
        (pkgs.writeShellScript "tablet-color" ''
          sleep 0.25
          ${pkgs.coreutils}/bin/timeout 15 ${pkgs.hyprpicker}/bin/hyprpicker -a
        '')
      ];
    tree = [(bin pkgs.sway "swaymsg") "-t" "get_tree" "-r"];
    type = [(bin pkgs.wtype "wtype")];
    workspace = [(bin (import ./tablet-workspaces.nix pkgs) "tablet-workspaces")];
    desktop = scope ++ [(bin pkgs.gtk3 "gtk-launch")];
    desktopAction = scope;
    # Desktop entries with Terminal=true need a terminal, not bare exec.
    terminalRun = scope ++ [(bin pkgs.alacritty "alacritty") "-e"];
    terminal = scope ++ [(bin pkgs.alacritty "alacritty")];
    keyboardMode = [
      (pkgs.writeShellScript "tablet-keyboard-mode" ''
        # Stevia gates input-method activation on this setting, but still
        # accepts explicit SetVisible calls while automatic opening is off.
        set -e
        key=/org/gnome/desktop/a11y/applications/screen-keyboard-enabled
        dconf=${bin pkgs.dconf "dconf"}
        if [ "$($dconf read "$key")" = true ]; then enabled=true; else enabled=false; fi
        if [ "$1" = toggle ]; then
          if [ "$enabled" = true ]; then enabled=false; else enabled=true; fi
          $dconf write "$key" "$enabled"
        fi
        if [ "$enabled" = true ]; then echo enabled; else echo disabled; fi
      '')
    ];
    close = [(bin pkgs.sway "swaymsg") "kill"];
    lock = scope ++ [(bin pkgs.swaylock "swaylock")];
    logout = [(bin pkgs.sway "swaymsg") "exit"];
    suspend = [control "suspend"];
    hibernate = [control "hibernate"];
    restart = [control "reboot"];
    shutdown = [control "poweroff"];
    backlight = [(bin pkgs.brightnessctl "brightnessctl") "-c" "backlight" "set"];
    autoBrightness = [
      (pkgs.writeShellScript "tablet-auto-brightness-toggle" ''
        flag="$XDG_RUNTIME_DIR/tablet-auto-brightness"
        if test -e "$flag"; then
          rm -f "$flag"
          ${control} --user stop tablet-auto-brightness.service
        else
          touch "$flag"
          ${control} --user start tablet-auto-brightness.service
        fi
      '')
    ];
    toggleKeyboard = [(bin kbToggle "tablet-input")];
    showKeyboard = [(bin kbToggle "tablet-input") "show"];
    hideKeyboard = [(bin kbToggle "tablet-input") "hide"];
    theme = [
      (pkgs.writeShellScript "orla-theme" ''
        set -eu
        mkdir -p "$(dirname "$TABLET_THEME")"
        if [[ -f $TABLET_THEME && $(<"$TABLET_THEME") == light ]]; then
          echo dark > "$TABLET_THEME"
        else
          echo light > "$TABLET_THEME"
        fi
      '')
    ];
    sound = scope ++ [(bin pkgs.pavucontrol "pavucontrol")];
    wifi = scope ++ [(bin pkgs.networkmanagerapplet "nm-connection-editor")];
    bluetooth = scope ++ [(bin pkgs.blueman "blueman-manager")];
    pairBluetooth = [
      (pkgs.writeShellScript "tablet-pair-bluetooth" ''
        bt=${bin pkgs.bluez "bluetoothctl"}
        exec ${bin (pkgs.python3.withPackages (ps: [ps.pexpect])) "python3"} ${./pair-bluetooth.py} "$bt" "$1"
      '')
    ];
    displays = scope ++ [(bin pkgs.wdisplays "wdisplays")];
    screenshot =
      scope
      ++ [
        (pkgs.writeShellScript "orla-screenshot" ''
          set -eo pipefail
          sleep 0.25
          args=()
          if [[ $1 == region ]]; then
            geometry=$(${pkgs.slurp}/bin/slurp) || exit 0
            args=(-g "$geometry")
          fi
          ${pkgs.grim}/bin/grim "''${args[@]}" - | ${pkgs.wl-clipboard}/bin/wl-copy --type image/png
        '')
      ];
    rotation = [
      (pkgs.writeShellScript "tablet-rotation-lock" ''
        flag="$XDG_RUNTIME_DIR/tablet-rotation-locked"
        if test -e "$flag"; then rm "$flag"; else touch "$flag"; fi
        ${control} --user restart tablet-rotation.service
      '')
    ];
    status = [
      (pkgs.writeShellScript "tablet-status" ''
        ${pkgs.brightnessctl}/bin/brightnessctl -c backlight -m | ${pkgs.coreutils}/bin/cut -d, -f4
        test -f "$XDG_RUNTIME_DIR/tablet-rotation-locked" && echo rotation
        test -f "$XDG_RUNTIME_DIR/tablet-auto-brightness" && echo auto-brightness
        exit 0
      '')
    ];
  };
in {
  commands =
    if sensors
    then commands
    else removeAttrs commands ["rotation" "autoBrightness"];
  hideEmptyWorkspaces = false;
  mono = "JetBrainsMono Nerd Font Mono";
  fontFile = "${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFontMono-Regular.ttf";
  colors = {
    dark = {
      bg = "#000000";
      fg = "#ffffff";
      focused = "#ffffff";
      inactive = "#666666";
    };
    light = {
      bg = "#f5ede0";
      fg = "#3a3630";
      focused = "#3a3630";
      inactive = "#999080";
    };
  };
}
