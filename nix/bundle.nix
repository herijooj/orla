{
  pkgs,
  settings,
  source ? ../shell,
}: let
  profile = pkgs.writeText "orla-profile.json" (builtins.toJSON settings);
in
  pkgs.runCommand "orla-shell" {} ''
    mkdir -p "$out"
    cp -r ${source}/. "$out/"
    ln -s ${profile} "$out/settings.json"
  ''
