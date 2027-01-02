{
  description = "Orla — a touch-first shell for Sway";
  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
  outputs = {nixpkgs, ...}: let
    each = nixpkgs.lib.genAttrs ["x86_64-linux" "aarch64-linux"];
    packages = each (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in
      {
        default = import ./nix/package.nix {inherit pkgs;};
        inherit (import ./nix/stevia.nix pkgs) stevia;
      }
      // nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
        orla-ink = pkgs.callPackage ./nix/orla-ink.nix {
          writepad = pkgs.callPackage ./nix/writepad.nix {};
        };
        orla-ink-panel = pkgs.callPackage ./nix/ink-panel.nix {
          inherit (packages.${system}) orla-ink;
        };
        stevia-ink = import ./nix/stevia-ink.nix {
          inherit (packages.${system}) stevia orla-ink-panel;
        };
        orlad = import ./nix/orlad.nix {inherit pkgs;};
        orla-with-orlad = import ./nix/package.nix {
          inherit pkgs;
          settings.commands.statusStream = ["${packages.${system}.orlad}/bin/orlad" "watch"];
        };
      });
  in {
    inherit packages;
    homeManagerModules.default = import ./nix/home-manager.nix;
    nixosModules.default = import ./nix/nixos.nix;
    checks = each (system: let
      pkgs = nixpkgs.legacyPackages.${system};
      builds = packages.${system};
    in
      builds
      // nixpkgs.lib.optionalAttrs (builds ? orlad) {
        orlad-protocol = pkgs.runCommand "orlad-protocol" {} ''
          cp ${./backend/orlad/test.py} test.py
          ln -s ${builds.orlad}/bin/orlad orlad
          ${pkgs.python3}/bin/python3 test.py
          touch "$out"
        '';
      });
    devShells = each (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      default = pkgs.mkShell {packages = [packages.${system}.default pkgs.alejandra pkgs.alacritty pkgs.jq pkgs.sway pkgs.dbus pkgs.libnotify pkgs.wtype pkgs.gnumake];};
    });
  };
}
