# Copy into a new directory. Replace alice, the home directory and system.
# Existing Home Manager users: keep your own stateVersion and import only
# the Orla module and settings, not this whole example.
{
  inputs = {
    orla.url = "github:herijooj/orla";
    nixpkgs.follows = "orla/nixpkgs";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    orla,
    nixpkgs,
    home-manager,
    ...
  }: {
    homeConfigurations.alice = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        orla.homeManagerModules.default
        {
          home = {
            username = "alice";
            homeDirectory = "/home/alice";
            stateVersion = "25.11";
          };
          wayland.windowManager.sway = {
            enable = true;
            systemd.enable = true;
            config.bars = [];
          };
          programs.orla = {
            enable = true;
            settings.revealMs = 5000;
          };
        }
      ];
    };
  };
}
