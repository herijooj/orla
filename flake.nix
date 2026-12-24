{
  description = "Orla — a touch-first shell for Sway";
  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
  outputs = {nixpkgs, ...}: let
    each = nixpkgs.lib.genAttrs ["x86_64-linux" "aarch64-linux"];
    packages = each (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      default = import ./nix/package.nix {inherit pkgs;};
      inherit (import ./nix/stevia.nix pkgs) stevia;
    });
  in {
    inherit packages;
    homeManagerModules.default = import ./nix/home-manager.nix;
    nixosModules.default = import ./nix/nixos.nix;
    checks = each (system: {inherit (packages.${system}) default stevia;});
    devShells = each (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      default = pkgs.mkShell {packages = [packages.${system}.default pkgs.alejandra pkgs.alacritty pkgs.jq pkgs.sway pkgs.dbus pkgs.wtype pkgs.gnumake];};
    });
  };
}
