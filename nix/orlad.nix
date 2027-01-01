# Experimental and opt-in. The default Orla package never pulls in Blood.
{pkgs}: let
  inherit (pkgs) lib;
  compiler = pkgs.stdenvNoCC.mkDerivation {
    pname = "blood";
    version = "0.0.28";
    src = pkgs.fetchurl {
      url = "https://github.com/anomalyco/blood/releases/download/v0.0.28/blood-0.0.28-linux-x86_64.tar.gz";
      hash = "sha256-ZyL0jsBAcBdZXAU5aCB3EyOFYHcQ8WV+N2aISmSDNls=";
    };
    sourceRoot = ".";
    dontStrip = true;
    installPhase = ''
      mkdir -p $out/bin
      cp -r blood blood-dev std-store share $out/bin/
      for f in $out/bin/blood{,-dev}; do
        patchelf --set-interpreter ${pkgs.stdenv.cc.bintools.dynamicLinker} "$f"
      done
    '';
  };
in
  pkgs.stdenvNoCC.mkDerivation {
    pname = "orlad";
    version = "0.1.0";
    src = lib.fileset.toSource {
      root = ../backend/orlad;
      fileset = lib.fileset.fileFilter (f: f.hasExt "blood" || f.name == "bus.c") ../backend/orlad;
    };
    nativeBuildInputs = [compiler pkgs.clang pkgs.lld];
    buildInputs = [pkgs.systemdLibs];
    BLOOD_CPU = "generic";
    buildPhase = ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      blood check --offline
      blood build --offline -o orlad
    '';
    installPhase = ''
      patchelf --add-rpath ${lib.makeLibraryPath [pkgs.systemdLibs]} orlad
      install -Dm755 orlad "$out/bin/orlad"
    '';
    meta = {
      description = "Optional Orla session state provider";
      platforms = ["x86_64-linux"];
      mainProgram = "orlad";
      license = lib.licenses.gpl3Plus;
    };
  }
