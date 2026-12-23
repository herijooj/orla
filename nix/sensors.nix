{
  pkgs,
  output,
}: let
  rotateDaemon = pkgs.writeShellScriptBin "sway-tablet-rotate" ''
    export LC_ALL=C
    prev=""
    while IFS= read -r line; do
      [[ "$line" =~ orientation[^:]*:[[:space:]]*(normal|left-up|right-up|bottom-up) ]] || continue
      case "''${BASH_REMATCH[1]}" in
        normal) transform=0 ;;
        right-up) transform=90 ;;
        bottom-up) transform=180 ;;
        left-up) transform=270 ;;
      esac
      if [ "$transform" != "$prev" ]; then
        ${pkgs.sway}/bin/swaymsg "output ${output} transform $transform" >/dev/null && prev="$transform"
      fi
    done < <(${pkgs.coreutils}/bin/stdbuf -oL ${pkgs.iio-sensor-proxy}/bin/monitor-sensor --accel)
    exit 1
  '';

  # Event-driven auto-brightness from iio-sensor-proxy's ALS; disabled by
  # default and gated on %t/tablet-auto-brightness.
  autoBrightnessDaemon = pkgs.writeShellScriptBin "sway-tablet-auto-brightness" ''
    export LC_ALL=C
    last=-100
    while IFS= read -r line; do
      [[ "$line" =~ Light\ changed:[[:space:]]*([0-9]+(\.[0-9]+)?) ]] || continue
      lux="''${BASH_REMATCH[1]}"
      target=$(${pkgs.gawk}/bin/awk -v lux="$lux" 'BEGIN {
        pct = int(8 + 18 * (log(lux + 1) / log(10)) + 0.5)
        if (pct < 8) pct = 8
        if (pct > 100) pct = 100
        print pct
      }')
      diff=$((target - last))
      if [ "$diff" -lt 0 ]; then diff=$((-diff)); fi
      if [ "$diff" -ge 4 ]; then
        ${pkgs.brightnessctl}/bin/brightnessctl -c backlight -q set "''${target}%" && last="$target"
      fi
    done < <(${pkgs.coreutils}/bin/stdbuf -oL ${pkgs.iio-sensor-proxy}/bin/monitor-sensor --light)
    exit 1
  '';
in {inherit rotateDaemon autoBrightnessDaemon;}
