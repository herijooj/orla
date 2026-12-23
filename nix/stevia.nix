pkgs: let
  # Sway lacks Phoc's hardware keyboard detector. Keep the tracker but
  # skip its listener; the tablet always allows the on-screen keyboard.
  stevia = pkgs.stevia.overrideAttrs (old: {
    postPatch =
      old.postPatch
      + ''
        substituteInPlace src/pos-wayland.c \
          --replace-fail 'self->zphoc_device_state_v1 &&' ""
        substituteInPlace src/pos-hw-tracker.c \
          --replace-fail 'zphoc_device_state_v1_add_listener (' 'if (device_state) zphoc_device_state_v1_add_listener ('
      '';
  });

  kbToggle = pkgs.writeShellScriptBin "tablet-input" ''
    bus() {
      ${pkgs.systemd}/bin/busctl --user --timeout=1s --auto-start=no "$1" sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 "''${@:2}"
    }
    case "$1" in
      hide) visible=false ;;
      show) visible=true ;;
      *)
        state=$(bus get-property Visible) || exit 1
        if [ "$state" = 'b true' ]; then visible=false; else visible=true; fi ;;
    esac
    bus call SetVisible b "$visible"
  '';
in {inherit stevia kbToggle;}
