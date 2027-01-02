{
  stdenv,
  cmake,
  qt6,
  kdePackages,
  orla-ink,
  pkgs,
}: let
  profile = import ./defaults.nix {inherit pkgs;};
  style = pkgs.writeText "orla-ink-style.json" (builtins.toJSON {
    inherit (profile) colors mono fontFile;
  });
in stdenv.mkDerivation {
  pname = "orla-ink-panel";
  version = "0.1.0";
  src = ../backend/ink-panel;
  postPatch = ''
    cp ${../shell/Key.qml} Key.qml
    cp ${style} style.json
  '';
  nativeBuildInputs = [cmake qt6.wrapQtAppsHook];
  buildInputs = [qt6.qtbase qt6.qtdeclarative qt6.qtwayland kdePackages.layer-shell-qt];
  cmakeFlags = ["-DRECOGNIZER=${orla-ink}/bin/orla-ink"];
  # Guard against Qt embedding the path only as UTF-16, invisible to Nix.
  postFixup = ''
    grep -aFq '${orla-ink}/bin/orla-ink' "$out/bin/.orla-ink-panel-wrapped"
  '';
  doCheck = true;
  checkPhase = ''
    export XDG_RUNTIME_DIR=$(mktemp -d)
    export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
    head -n 376 ${orla-ink.sample} | timeout 15 ./orla-ink-panel --smoke-test
  '';
}
