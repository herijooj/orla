{
  config,
  lib,
  ...
}: {
  options.programs.orla.enable = lib.mkEnableOption "system prerequisites for Orla on Sway";
  config = lib.mkIf config.programs.orla.enable {
    programs.sway.enable = lib.mkDefault true;
    programs.dconf.enable = lib.mkDefault true;
    services.upower.enable = lib.mkDefault true;
    hardware.sensor.iio.enable = lib.mkDefault true;
    security.pam.services.swaylock = {};
  };
}
