{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.orla;
  inherit (import ./stevia.nix pkgs) stevia kbToggle;
  sensors = import ./sensors.nix {
    inherit pkgs;
    output = cfg.sensors.output;
  };
  package = import ./package.nix {
    inherit pkgs;
    inherit (cfg) settings source;
    sensors = cfg.sensors.enable;
  };
  service = description: command: {
    Unit = {
      Description = description;
      PartOf = [cfg.target];
    };
    Install.WantedBy = [cfg.target];
    Service = {
      ExecStart = command;
      Restart = "on-failure";
      RestartSec = 3;
    };
  };
in {
  options.programs.orla = {
    enable = lib.mkEnableOption "Orla, a touch-first Sway shell";
    settings = lib.mkOption {
      type = (pkgs.formats.json {}).type;
      default = {};
      description = "Overrides merged with Orla's default profile.";
    };
    source = lib.mkOption {
      type = lib.types.path;
      default = ../shell;
      description = "QML directory containing shell.qml.";
    };
    target = lib.mkOption {
      type = lib.types.str;
      default = "sway-session.target";
      description = "User session target that starts Orla.";
    };
    keyboard.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Start the Sway-compatible Stevia keyboard. Disable if already provided.";
    };
    sensors.enable = lib.mkEnableOption "IIO screen rotation and ambient brightness controls";
    sensors.output = lib.mkOption {
      type = lib.types.strMatching "[A-Za-z0-9_.-]+";
      default = "eDP-1";
      description = "Built-in Sway output to rotate.";
    };
  };
  config = lib.mkIf cfg.enable {
    home.packages = [package kbToggle pkgs.nerd-fonts.jetbrains-mono pkgs.morewaita-icon-theme];
    fonts.fontconfig.enable = true;
    dconf.settings = lib.mkIf cfg.keyboard.enable {
      "org/gnome/desktop/a11y/applications".screen-keyboard-enabled = lib.mkDefault true;
      "mobi/phosh/osk".ignore-hw-keyboards = lib.mkDefault true;
    };
    systemd.user.services = {
      orla = service "Orla desktop shell" "${package}/bin/orla";
      orla-keyboard = lib.mkIf cfg.keyboard.enable (service "Orla touch keyboard" "${stevia}/bin/phosh-osk-stevia");
      tablet-rotation = lib.mkIf cfg.sensors.enable (lib.recursiveUpdate (service "Orla rotation" "${sensors.rotateDaemon}/bin/sway-tablet-rotate") {
        Unit.ConditionPathExists = "!%t/tablet-rotation-locked";
      });
      tablet-auto-brightness = lib.mkIf cfg.sensors.enable {
        Unit = {
          Description = "Orla ambient brightness";
          PartOf = [cfg.target];
          ConditionPathExists = "%t/tablet-auto-brightness";
        };
        Service.ExecStart = "${sensors.autoBrightnessDaemon}/bin/sway-tablet-auto-brightness";
      };
    };
  };
}
